module Spirely
  module Api
    module V1
      module Admin
        # Ministry Planning → putting PCO Calendar events (mirrored by
        # PcoCalendarSyncJob) into ministries. Assignments are part of the
        # draft plan (Spirely::PlanningDraft), so staff don't see them until
        # they're published. Spirely::PlanningSuggestions makes the guesses.
        class PlanningEventsController < BaseController
          before_action :require_admin!
          before_action -> { require_module!("planning") }

          rescue_from ActiveRecord::RecordNotFound do
            render json: { error: "Not found", code: "not_found" }, status: :not_found
          end

          STATUSES = %w[all assigned unassigned].freeze

          # GET /api/v1/admin/planning/events
          #   status=all|assigned|unassigned, ministry_id=, q=
          # Current events (ones with dates in the sync window), soonest first.
          def index
            events = Current.church.calendar_events.current.to_a
            assigned = draft.assignments
            counts = { all: events.size, assigned: events.count { |e| assigned.key?(e.id) } }
            counts[:unassigned] = counts[:all] - counts[:assigned]

            events = filter(events, assigned)
            stats = instance_stats(events.map(&:id))
            events = events.sort_by { |e| [stats.dig(e.id, :first) || Time.zone.at(0), e.name.downcase, e.id] }
            suggestions = Spirely::PlanningSuggestions.new(Current.church)
                                                     .for(events.reject { |e| assigned.key?(e.id) })

            render json: {
              events: events.map { |e| event_json(e, stats[e.id], suggestions[e.id]) },
              counts: counts,
              last_synced_at: Current.church.sync_setting&.calendar_last_synced_at,
            }
          end

          # PATCH /api/v1/admin/planning/events/:id  { ministry_id } (null unassigns)
          def update
            event = Current.church.calendar_events.find(params[:id])
            if params[:ministry_id].present?
              ministry = Current.church.planning_ministries.active.find(params[:ministry_id])
              assignment = Current.church.planning_assignments.find_or_initialize_by(calendar_event: event)
              assignment.update!(ministry: ministry)
            else
              Current.church.planning_assignments.where(calendar_event: event).delete_all
            end

            render json: event_json(event, instance_stats([event.id])[event.id], nil)
          end

          # POST /api/v1/admin/planning/events/accept_suggestions  { event_ids: [] }
          # Assigns each given unassigned event to its suggested ministry.
          def accept_suggestions
            events = Current.church.calendar_events.current.where(id: Array(params[:event_ids]))
                                                   .where.not(id: Current.church.planning_assignments.select(:calendar_event_id))
            suggestions = Spirely::PlanningSuggestions.new(Current.church).for(events)
            now = Time.current
            rows = suggestions.map do |event_id, s|
              { church_id: Current.church.id, calendar_event_id: event_id, ministry_id: s[:ministry_id],
                created_at: now, updated_at: now }
            end
            Spirely::PlanningAssignment.insert_all!(rows) if rows.any?

            render json: { assigned: rows.size }
          end

          private

          def draft
            @draft ||= Spirely::PlanningDraft.new(Current.church)
          end

          def filter(events, assigned)
            status = STATUSES.include?(params[:status]) ? params[:status] : "all"
            events = events.select { |e| assigned.key?(e.id) } if status == "assigned"
            events = events.reject { |e| assigned.key?(e.id) } if status == "unassigned"
            events = events.select { |e| assigned[e.id] == params[:ministry_id].to_i } if params[:ministry_id].present?
            if params[:q].present?
              q = params[:q].to_s.downcase.strip
              events = events.select { |e| e.name.downcase.include?(q) }
            end
            events
          end

          # { event id => { count:, first:, last: } } over current dates.
          def instance_stats(event_ids)
            Current.church.calendar_event_instances.current.where(calendar_event_id: event_ids)
                   .group(:calendar_event_id)
                   .pluck(:calendar_event_id, Arel.sql("COUNT(*)"), Arel.sql("MIN(starts_at)"), Arel.sql("MAX(starts_at)"))
                   .to_h { |id, count, first, last| [id, { count: count, first: first, last: last }] }
          end

          def event_json(event, stats, suggestion)
            {
              id: event.id, name: event.name, summary: event.summary, tags: event.tag_names,
              instances_count: stats&.dig(:count) || 0,
              first_starts_at: stats&.dig(:first), last_starts_at: stats&.dig(:last),
              ministry_id: draft.assignments[event.id],
              draft_status: draft.assignment_status(event.id),
              suggestion: suggestion,
            }
          end
        end
      end
    end
  end
end
