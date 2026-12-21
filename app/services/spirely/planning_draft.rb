module Spirely
  # The Ministry Planning draft: a church's live domain and ministry rows,
  # compared with the latest Spirely::PlanningVersion.
  #
  # Admins edit the rows directly; staff see only published versions. So
  # "the draft" is just the rows, publishing saves a snapshot of them, and
  # discarding puts the rows back to the last snapshot. Nothing records the
  # edits themselves: what changed is worked out by comparing the two.
  #
  # Snapshot shape (PlanningVersion#snapshot), active rows only:
  #   { "domains"    => [{ "id", "name", "color", "position" }],
  #     "ministries" => [{ "id", "domain_id", "name", "leader_person_id", "position" }] }
  class PlanningDraft
    class Error < StandardError
      attr_reader :code

      def initialize(message, code)
        super(message)
        @code = code
      end
    end

    def initialize(church)
      @church = church
    end

    def published
      @published = @church.planning_versions.newest_first.first unless defined?(@published)
      @published
    end

    def domains = @church.planning_domains.active.ordered.to_a

    def ministries = @church.planning_ministries.active.ordered.includes(:leader).to_a

    def snapshot
      {
        "domains" => domains.map { |d| { "id" => d.id, "name" => d.name, "color" => d.color, "position" => d.position } },
        "ministries" => ministries.map do |m|
          { "id" => m.id, "domain_id" => m.domain_id, "name" => m.name,
            "leader_person_id" => m.leader_person_id, "position" => m.position }
        end,
      }
    end

    def has_changes? = changes.any?

    # What's different from the last published version, as a list for the
    # "In this draft" panel. Moving a row changes its neighbours' positions
    # too, so order is compared per domain ("reordered"), not per row.
    def changes
      @changes ||= domain_changes + ministry_changes + reorder_changes
    end

    # "new", "changed" or nil, for a domain's badge.
    def domain_status(domain)
      before = published_domains[domain.id]
      return "new" unless before
      "changed" if before["name"] != domain.name || before["color"] != domain.color
    end

    # "new", "moved", "changed" or nil, for a ministry's badge.
    def ministry_status(ministry)
      before = published_ministries[ministry.id]
      return "new" unless before
      return "moved" if before["domain_id"] != ministry.domain_id
      "changed" if before["name"] != ministry.name || before["leader_person_id"] != ministry.leader_person_id
    end

    def publish!(account:, note: nil)
      raise Error.new("Nothing has changed since the last publish.", "no_changes") unless has_changes?

      @church.with_lock do
        @church.planning_versions.create!(
          number: (@church.planning_versions.maximum(:number) || 0) + 1,
          snapshot: snapshot, note: note.presence, published_by: account, published_at: Time.current
        )
      end
    end

    # Puts every domain and ministry back the way the last version had it.
    # Rows added since are deleted; rows deleted since come back.
    def discard!
      raise Error.new("Nothing has been published yet.", "nothing_published") unless published

      ActiveRecord::Base.transaction do
        published.domains.each do |d|
          @church.planning_domains.find_by(id: d["id"])
                 &.update!(name: d["name"], color: d["color"], position: d["position"], archived_at: nil)
        end
        published.ministries.each do |m|
          @church.planning_ministries.find_by(id: m["id"])
                 &.update!(domain_id: m["domain_id"], name: m["name"], leader_person_id: m["leader_person_id"],
                           position: m["position"], archived_at: nil)
        end
        @church.planning_ministries.active.where.not(id: published_ministries.keys).each { |m| remove!(m) }
        @church.planning_domains.active.where.not(id: published_domains.keys).each { |d| remove!(d) }
      end
      reset!
    end

    # Deletes a domain or ministry from the draft. One that's in the
    # published version is only archived, so discarding can bring it back.
    def remove!(record)
      published_ids = record.is_a?(PlanningDomain) ? published_domains : published_ministries
      if published_ids.key?(record.id) || ever_published?(record)
        record.update!(archived_at: Time.current)
      else
        record.destroy!
      end
      reset!
    end

    # Puts `record` at `position` among `siblings` (same domain, or all
    # domains) and renumbers them 0, 1, 2… so there are no gaps or ties.
    def self.place(record, siblings, position)
      others = siblings.where.not(id: record.id).ordered.to_a
      index = position.nil? ? others.size : position.to_i.clamp(0, others.size)
      others.insert(index, record).each_with_index do |row, i|
        row.update_columns(position: i, updated_at: Time.current) if row.persisted? && row.position != i
        row.position = i
      end
      record.save! if record.new_record? || record.changed?
    end

    # Renumbers what's left in a domain after a ministry moves out of it.
    def self.close_gap(siblings)
      siblings.ordered.each_with_index do |row, i|
        row.update_columns(position: i) if row.position != i
      end
    end

    private

    def reset!
      remove_instance_variable(:@published) if defined?(@published)
      @changes = @published_domains = @published_ministries = nil
    end

    def ever_published?(record)
      key = record.is_a?(PlanningDomain) ? "domains" : "ministries"
      @church.planning_versions.where("snapshot -> ? @> ?", key, [{ id: record.id }].to_json).exists?
    end

    def published_domains
      @published_domains ||= (published&.domains || []).index_by { |d| d["id"] }
    end

    def published_ministries
      @published_ministries ||= (published&.ministries || []).index_by { |m| m["id"] }
    end

    def domain_changes
      current = domains
      list = current.flat_map do |d|
        before = published_domains[d.id]
        next [change("added", "domain", d.id, d.name)] unless before

        out = []
        out << change("renamed", "domain", d.id, d.name, from: before["name"], to: d.name) if before["name"] != d.name
        out << change("updated", "domain", d.id, d.name, fields: ["color"]) if before["color"] != d.color
        out
      end
      ids = current.map(&:id)
      list + published_domains.values.reject { |d| ids.include?(d["id"]) }
                              .map { |d| change("removed", "domain", d["id"], d["name"]) }
    end

    def ministry_changes
      current = ministries
      names = domains.to_h { |d| [d.id, d.name] }
      list = current.flat_map do |m|
        before = published_ministries[m.id]
        next [change("added", "ministry", m.id, m.name)] unless before

        out = []
        if before["domain_id"] != m.domain_id
          out << change("moved", "ministry", m.id, m.name,
                        from: published_domains.dig(before["domain_id"], "name"), to: names[m.domain_id])
        end
        out << change("renamed", "ministry", m.id, m.name, from: before["name"], to: m.name) if before["name"] != m.name
        out << change("updated", "ministry", m.id, m.name, fields: ["leader"]) if before["leader_person_id"] != m.leader_person_id
        out
      end
      ids = current.map(&:id)
      list + published_ministries.values.reject { |m| ids.include?(m["id"]) }
                                 .map { |m| change("removed", "ministry", m["id"], m["name"]) }
    end

    # A domain is "reordered" when the ministries that were in it before and
    # still are now aren't in the same order; the plan when its domains
    # aren't.
    def reorder_changes
      list = []
      list << change("reordered", "plan", nil, nil) if out_of_order?(published_domains.values, domains.map(&:id))

      current = ministries.group_by(&:domain_id)
      before = published_ministries.values.group_by { |m| m["domain_id"] }
      domains.each do |d|
        next unless before[d.id]
        list << change("reordered", "domain", d.id, d.name) if out_of_order?(before[d.id], (current[d.id] || []).map(&:id))
      end
      list
    end

    def out_of_order?(before_rows, now_ids)
      before_ids = before_rows.sort_by { |r| r["position"] }.map { |r| r["id"] }
      common = before_ids & now_ids
      common != (now_ids & before_ids)
    end

    def change(action, item, id, name, **extra)
      { action: action, item: item, id: id, name: name }.compact.merge(extra)
    end
  end
end
