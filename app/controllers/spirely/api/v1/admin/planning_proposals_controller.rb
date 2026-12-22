module Spirely
  module Api
    module V1
      module Admin
        # Ministry Planning → proposed events: things planned in Spirely
        # before they're in PCO (Spirely::PlanningProposal). Part of the
        # draft plan (Spirely::PlanningDraft), so staff don't see them until
        # they're published.
        class PlanningProposalsController < BaseController
          before_action :require_admin!
          before_action -> { require_module!("planning") }

          rescue_from ActiveRecord::RecordNotFound do
            render json: { error: "Not found", code: "not_found" }, status: :not_found
          end
          rescue_from ActiveRecord::RecordInvalid do |e|
            render json: { error: e.record.errors.full_messages.first, code: "validation_error" },
                   status: :unprocessable_entity
          end
          rescue_from Date::Error do
            render json: { error: "Dates look like 2027-07-05.", code: "validation_error" },
                   status: :unprocessable_entity
          end

          # GET /api/v1/admin/planning/proposals?ministry_id=&from=&to=
          def index
            list = Current.church.planning_proposals.active.ordered.includes(:calendar_event)
            list = list.where(ministry_id: params[:ministry_id]) if params[:ministry_id].present?
            list = list.between(date_param(:from), date_param(:to))
            render json: { proposals: list.map { |p| proposal_json(p) } }
          end

          # POST /api/v1/admin/planning/proposals
          def create
            proposal = Current.church.planning_proposals.new(proposal_params)
            apply_links(proposal)
            proposal.save!
            render json: proposal_json(proposal), status: :created
          end

          # PATCH /api/v1/admin/planning/proposals/:id
          def update
            proposal = Current.church.planning_proposals.active.find(params[:id])
            proposal.assign_attributes(proposal_params)
            apply_links(proposal)
            proposal.save!
            render json: proposal_json(proposal)
          end

          # DELETE /api/v1/admin/planning/proposals/:id
          def destroy
            draft.remove!(Current.church.planning_proposals.active.find(params[:id]))
            head :no_content
          end

          private

          def draft
            @draft ||= Spirely::PlanningDraft.new(Current.church)
          end

          def proposal_params
            params.permit(:name, :kind, :status, :starts_on, :ends_on, :time_note, :note, :for_families)
          end

          # ministry_id and calendar_event_id must be this church's; a blank
          # value clears them (church-wide, or not linked to PCO).
          def apply_links(proposal)
            if params.key?(:ministry_id)
              proposal.ministry = params[:ministry_id].presence &&
                                  Current.church.planning_ministries.active.find(params[:ministry_id])
            end
            return unless params.key?(:calendar_event_id)

            proposal.calendar_event = params[:calendar_event_id].presence &&
                                      Current.church.calendar_events.find(params[:calendar_event_id])
          end

          def date_param(key)
            params[key].present? ? Date.iso8601(params[key].to_s) : nil
          end

          def proposal_json(proposal)
            {
              id: proposal.id, ministry_id: proposal.ministry_id, name: proposal.name, kind: proposal.kind,
              status: proposal.status, starts_on: proposal.starts_on, ends_on: proposal.ends_on,
              time_note: proposal.time_note, note: proposal.note, for_families: proposal.for_families,
              calendar_event: proposal.calendar_event && { id: proposal.calendar_event.id, name: proposal.calendar_event.name },
              draft_status: draft.proposal_status(proposal),
            }
          end
        end
      end
    end
  end
end
