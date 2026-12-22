module Spirely
  # Read-only mirror of PCO Calendar into Spirely::CalendarEvent and
  # CalendarEventInstance, for Ministry Planning: staff put events into
  # ministries, and the timeline draws their dates. Runs for churches with
  # Ministry Planning on — scheduled by the host app, plus Settings' "Sync
  # Now". Never writes to PCO.
  #
  # Every standard (not blockout) date from WINDOW_BACK ago to
  # WINDOW_AHEAD from now, with its event and tags, in one paged request;
  # tag group names come from one more. Dates PCO no longer lists inside
  # the window get removed_at, and so do events left with no current
  # dates. Dates outside the window are left alone.
  #
  # A 403 means this church's PCO connection can't read Calendar (a PAT
  # user without Calendar access). That's recorded on SyncSetting rather
  # than raised, since retrying won't help.
  class PcoCalendarSyncJob < ApplicationJob
    include Spirely::PcoFetching

    BASE         = "/calendar/v2"
    WINDOW_BACK  = 26.weeks
    WINDOW_AHEAD = 52.weeks

    def perform(church_id)
      church = Church.find(church_id)
      return unless church.module_enabled?("planning")
      return unless church.church_integration&.pco_connected?

      @church  = church
      @client  = Spirely::PcoClient.new(church.church_integration)
      settings = church.sync_setting || church.create_sync_setting!

      tags = fetch_tags
      sync_instances(tags)

      settings.update!(calendar_last_synced_at: Time.current, calendar_access_denied_at: nil)
    rescue Spirely::PcoApiError => e
      raise unless e.status == 403

      Rails.logger.warn("[Spirely] PcoCalendarSyncJob: PCO denied Calendar access for church #{church_id}")
      settings&.update!(calendar_access_denied_at: Time.current)
    rescue Spirely::PcoError => e
      Rails.logger.error("[Spirely] PcoCalendarSyncJob failed for church #{church_id}: #{e.message}")
      raise
    end

    private

    # { tag id => { "id", "name", "group" } }
    def fetch_tags
      response = fetch_all("#{BASE}/tag_groups", { "include" => "tags" }, with_included: true)
      names = index_included(response[:included], "Tag")
      response[:data].each_with_object({}) do |group, out|
        Array(group.dig("relationships", "tags", "data")).each do |ref|
          name = names.dig(ref["id"], "attributes", "name")
          next unless name

          out[ref["id"]] = { "id" => ref["id"], "name" => name, "group" => group.dig("attributes", "name") }
        end
      end
    end

    def sync_instances(tags)
      from = WINDOW_BACK.ago
      to   = WINDOW_AHEAD.from_now
      response = fetch_all("#{BASE}/event_instances",
                           { "where[starts_at][gte]" => from.iso8601, "where[starts_at][lte]" => to.iso8601,
                             "where[kind]" => "standard", "include" => "event,tags", "order" => "starts_at" },
                           with_included: true)
      events = index_included(response[:included], "Event")
      records = {}

      seen = response[:data].filter_map do |pco|
        event_id = pco.dig("relationships", "event", "data", "id")
        next unless event_id && events[event_id]

        event = records[event_id] ||= upsert_event(events[event_id], instance_tags(pco, tags))
        upsert_instance(event, pco)
        pco["id"]
      end

      @church.calendar_event_instances.current.where(starts_at: from..to).where.not(pco_instance_id: seen)
             .update_all(removed_at: Time.current)
      @church.calendar_events.current.where.not(
        id: @church.calendar_event_instances.current.select(:calendar_event_id)
      ).update_all(removed_at: Time.current)
    end

    # An instance's tags are its event's; PCO doesn't tag single dates.
    def instance_tags(pco, tags)
      Array(pco.dig("relationships", "tags", "data")).filter_map { |ref| tags[ref["id"]] }
    end

    def upsert_event(pco, tags)
      attrs = pco["attributes"] || {}
      event = @church.calendar_events.find_or_initialize_by(pco_event_id: pco["id"])
      event.assign_attributes(name: attrs["name"].presence || "Untitled event", summary: attrs["summary"].presence,
                              visible_in_church_center: attrs["visible_in_church_center"] == true,
                              approval_status: attrs["approval_status"], tags: tags, removed_at: nil)
      event.pco_last_synced_at = Time.current if event.changed?
      save_if_changed(event)
    end

    def upsert_instance(event, pco)
      attrs = pco["attributes"]
      instance = @church.calendar_event_instances.find_or_initialize_by(pco_instance_id: pco["id"])
      instance.assign_attributes(calendar_event: event, starts_at: attrs["starts_at"], ends_at: attrs["ends_at"],
                                 all_day: attrs["all_day_event"] == true, canceled: attrs["canceled"] == true,
                                 location: attrs["location"].presence,
                                 recurrence: attrs["recurrence_description"].presence, removed_at: nil)
      save_if_changed(instance)
    end
  end
end
