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
  #   { "domains"     => [{ "id", "name", "color", "position" }],
  #     "ministries"  => [{ "id", "domain_id", "name", "leader_person_id", "position" }],
  #     "assignments" => [{ "event_id", "ministry_id" }],
  #     "proposals"   => [{ "id", PlanningProposal::FIELDS… }] }
  #
  # Assignments put PCO Calendar events (Spirely::CalendarEvent) into
  # ministries; proposals are events planned in Spirely before they're in
  # PCO. Versions published before either existed have none.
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
        "assignments" => assignments.sort.map { |event_id, ministry_id| { "event_id" => event_id, "ministry_id" => ministry_id } },
        "proposals" => proposals.map(&:snapshot_attributes),
      }
    end

    def proposals = @church.planning_proposals.active.ordered.to_a

    # { calendar event id => ministry id } as the draft has them.
    def assignments
      @assignments ||= @church.planning_assignments.pluck(:calendar_event_id, :ministry_id).to_h
    end

    def has_changes? = changes.any?

    # What's different from the last published version, as a list for the
    # "In this draft" panel. Moving a row changes its neighbours' positions
    # too, so order is compared per domain ("reordered"), not per row.
    def changes
      @changes ||= domain_changes + ministry_changes + reorder_changes + assignment_changes + proposal_changes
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

    # "new", "moved", "removed" or nil, for an event's assignment.
    def assignment_status(event_id)
      before = published_assignments[event_id]
      now = assignments[event_id]
      return nil if before == now
      return "new" if before.nil?
      now.nil? ? "removed" : "moved"
    end

    # "new", "changed" or nil, for a proposal's badge.
    def proposal_status(proposal)
      before = published_proposals[proposal.id]
      return "new" unless before
      "changed" if before.except("id") != proposal.snapshot_attributes.except("id")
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
        restore_proposals!
        @church.planning_ministries.active.where.not(id: published_ministries.keys).each { |m| remove!(m) }
        @church.planning_domains.active.where.not(id: published_domains.keys).each { |d| remove!(d) }
        restore_assignments!
      end
      reset!
    end

    # Deletes a domain or ministry from the draft. One that's in the
    # published version is only archived, so discarding can bring it back.
    # A ministry's events are unassigned and its proposals removed too;
    # discarding brings them back.
    def remove!(record)
      if record.is_a?(PlanningMinistry)
        PlanningAssignment.where(ministry_id: record.id).delete_all
        record.proposals.active.each { |p| remove!(p) }
      end
      published_ids = case record
                      when PlanningDomain then published_domains
                      when PlanningMinistry then published_ministries
                      else published_proposals
                      end
      if published_ids.key?(record.id)
        record.update!(archived_at: Time.current)
      else
        # A published proposal moved into this new ministry is archived
        # above but still points here; discard puts its ministry back.
        PlanningProposal.where(ministry_id: record.id).update_all(ministry_id: nil) if record.is_a?(PlanningMinistry)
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
      @changes = @published_domains = @published_ministries = @published_assignments = @assignments = nil
      @published_proposals = nil
    end

    def published_proposals
      @published_proposals ||= (published&.proposals || []).index_by { |p| p["id"] }
    end

    # Puts published proposals back as they were (even out of a ministry
    # added since, so removing that ministry doesn't take them), and removes
    # ones added since. A proposal whose ministry or PCO event is gone for
    # good is dropped.
    def restore_proposals!
      ministry_ids = @church.planning_ministries.pluck(:id).to_set
      event_ids = @church.calendar_events.pluck(:id).to_set
      published_proposals.each_value do |p|
        record = @church.planning_proposals.find_by(id: p["id"])
        next unless record
        next if p["ministry_id"] && !ministry_ids.include?(p["ministry_id"])

        attrs = p.slice(*PlanningProposal::FIELDS)
        attrs["calendar_event_id"] = nil unless event_ids.include?(attrs["calendar_event_id"])
        record.update!(attrs.merge("archived_at" => nil))
      end
      @church.planning_proposals.active.where.not(id: published_proposals.keys).each { |p| remove!(p) }
    end

    # One line per ministry (and one for church-wide) whose proposals
    # changed: how many were added, removed and edited.
    def proposal_changes
      counts = Hash.new { |h, k| h[k] = { added: 0, removed: 0, changed: 0 } }
      current = proposals
      current.each do |p|
        status = proposal_status(p)
        counts[p.ministry_id][:added] += 1 if status == "new"
        counts[p.ministry_id][:changed] += 1 if status == "changed"
      end
      ids = current.map(&:id).to_set
      published_proposals.each_value do |p|
        counts[p["ministry_id"]][:removed] += 1 unless ids.include?(p["id"])
      end

      names = ministries.to_h { |m| [m.id, m.name] }
      counts.filter_map do |ministry_id, c|
        if ministry_id.nil?
          change("proposals_changed", "church", nil, "Church-wide", **c)
        else
          name = names[ministry_id] || published_ministries.dig(ministry_id, "name")
          change("proposals_changed", "ministry", ministry_id, name, **c) if name
        end
      end
    end

    def published_assignments
      @published_assignments ||= (published&.assignments || []).to_h { |a| [a["event_id"], a["ministry_id"]] }
    end

    # Replaces the draft's assignments with the published ones, skipping any
    # whose event or ministry no longer exists.
    def restore_assignments!
      @church.planning_assignments.delete_all
      events = @church.calendar_events.where(id: published_assignments.keys).pluck(:id).to_set
      ministries = @church.planning_ministries.active.where(id: published_assignments.values).pluck(:id).to_set
      now = Time.current
      rows = published_assignments.filter_map do |event_id, ministry_id|
        next unless events.include?(event_id) && ministries.include?(ministry_id)

        { church_id: @church.id, calendar_event_id: event_id, ministry_id: ministry_id, created_at: now, updated_at: now }
      end
      PlanningAssignment.insert_all!(rows) if rows.any?
    end

    # One line per ministry whose events changed, with how many came in and
    # went out, rather than one per event: a first pass can touch hundreds.
    def assignment_changes
      added = Hash.new(0)
      removed = Hash.new(0)
      (published_assignments.keys | assignments.keys).each do |event_id|
        before = published_assignments[event_id]
        now = assignments[event_id]
        next if before == now

        removed[before] += 1 if before
        added[now] += 1 if now
      end

      names = ministries.to_h { |m| [m.id, m.name] }
      (added.keys | removed.keys).filter_map do |id|
        name = names[id] || published_ministries.dig(id, "name")
        next unless name

        change("events_changed", "ministry", id, name, added: added[id], removed: removed[id])
      end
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
