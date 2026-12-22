module Spirely
  module Api
    module V1
      # Ministry Planning → Timeline: the plan's domains and ministries, with
      # the PCO Calendar dates (mirrored by PcoCalendarSyncJob) and proposed
      # events that fall in a date range.
      #
      # Staff (Membership#staff?) and admins see the published version
      # (Spirely::PlanningVersion), so lanes, assignments and proposals are
      # read from its snapshot. Admins can ask for view=draft, the live rows
      # (Spirely::PlanningDraft). The dates themselves always come from the
      # latest sync, whichever version is shown.
      class PlanningTimelineController < BaseController
        MAX_DAYS = 366

        before_action -> { require_module!("planning") }
        before_action :require_staff_or_admin!

        # GET /api/v1/planning/timeline?from=2027-01-01&to=2027-12-31&view=published|draft
        def show
          from, to = range
          return render_bad_range unless from && to && from <= to && (to - from).to_i < MAX_DAYS

          plan = admin? && params[:view] == "draft" ? draft_plan : published_plan
          render json: {
            view: plan[:view],
            published: draft.published && { number: draft.published.number, published_at: draft.published.published_at },
            domains: plan[:domains],
            events: plan[:view] == "published" && !draft.published ? [] : events_json(from, to, plan[:assignments]),
            proposals: plan[:proposals].select { |p| overlaps?(p, from, to) }
                                       .sort_by { |p| [p["starts_on"], p["name"].to_s.downcase] }
                                       .map { |p| proposal_json(p) },
          }
        end

        private

        def require_staff_or_admin!
          return if admin? || Current.membership&.staff?

          render json: { error: "Forbidden", code: "forbidden" }, status: :forbidden
        end

        def draft
          @draft ||= Spirely::PlanningDraft.new(Current.church)
        end

        def range
          [Date.iso8601(params[:from].to_s), Date.iso8601(params[:to].to_s)]
        rescue Date::Error
          [nil, nil]
        end

        def render_bad_range
          render json: { error: "Pick dates a year apart or less, like from=2027-01-01&to=2027-12-31.",
                         code: "validation_error" }, status: :unprocessable_entity
        end

        def published_plan
          version = draft.published
          return { view: "published", domains: [], assignments: {}, proposals: [] } unless version

          plan_json("published", version.domains, version.ministries,
                    version.assignments.to_h { |a| [a["event_id"], a["ministry_id"]] }, version.proposals)
        end

        def draft_plan
          ministries = draft.ministries.map do |m|
            { "id" => m.id, "domain_id" => m.domain_id, "name" => m.name,
              "leader_person_id" => m.leader_person_id, "position" => m.position }
          end
          domains = draft.domains.map { |d| { "id" => d.id, "name" => d.name, "color" => d.color, "position" => d.position } }
          plan_json("draft", domains, ministries, draft.assignments, draft.proposals.map(&:snapshot_attributes))
        end

        def plan_json(view, domains, ministries, assignments, proposals)
          leaders = Current.church.people.where(id: ministries.filter_map { |m| m["leader_person_id"] })
                           .to_h { |p| [p.id, p.full_name] }
          by_domain = ministries.sort_by { |m| m["position"] }.group_by { |m| m["domain_id"] }
          {
            view: view,
            domains: domains.sort_by { |d| d["position"] }.map do |d|
              {
                id: d["id"], name: d["name"], color: d["color"], position: d["position"],
                ministries: (by_domain[d["id"]] || []).map do |m|
                  { id: m["id"], name: m["name"], position: m["position"], leader_name: leaders[m["leader_person_id"]] }
                end,
              }
            end,
            assignments: assignments,
            proposals: proposals,
          }
        end

        def events_json(from, to, assignments)
          Current.church.calendar_event_instances.current
                 .joins(:calendar_event).merge(Spirely::CalendarEvent.current)
                 .where(starts_at: from.beginning_of_day..to.end_of_day)
                 .order(:starts_at, :id)
                 .includes(:calendar_event)
                 .map do |i|
            {
              id: i.id, event_id: i.calendar_event_id, name: i.calendar_event.name,
              starts_at: i.starts_at, ends_at: i.ends_at, all_day: i.all_day, canceled: i.canceled,
              location: i.location, recurrence: i.recurrence,
              ministry_id: assignments[i.calendar_event_id],
            }
          end
        end

        def overlaps?(proposal, from, to)
          starts = Date.iso8601(proposal["starts_on"].to_s)
          ends = proposal["ends_on"].present? ? Date.iso8601(proposal["ends_on"].to_s) : starts
          starts <= to && ends >= from
        end

        def proposal_json(p)
          {
            id: p["id"], ministry_id: p["ministry_id"], name: p["name"], kind: p["kind"], status: p["status"],
            starts_on: p["starts_on"], ends_on: p["ends_on"], time_note: p["time_note"], note: p["note"],
            for_families: p["for_families"],
          }
        end
      end
    end
  end
end
