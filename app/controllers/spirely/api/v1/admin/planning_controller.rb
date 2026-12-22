module Spirely
  module Api
    module V1
      module Admin
        # Ministry Planning → Ministries & lanes: admins edit the draft plan
        # (domains and the ministries in them), then publish it or throw it
        # away. Spirely::PlanningDraft explains how drafts work.
        class PlanningController < BaseController
          before_action :require_admin!
          before_action -> { require_module!("planning") }

          rescue_from ActiveRecord::RecordNotFound do
            render json: { error: "Not found", code: "not_found" }, status: :not_found
          end
          rescue_from ActiveRecord::RecordInvalid do |e|
            render json: { error: e.record.errors.full_messages.first, code: "validation_error" },
                   status: :unprocessable_entity
          end
          rescue_from Spirely::PlanningDraft::Error do |e|
            render json: { error: e.message, code: e.code }, status: :unprocessable_entity
          end

          # GET /api/v1/admin/planning
          def show
            ministries = draft.ministries.group_by(&:domain_id)
            render json: {
              domains: draft.domains.map do |d|
                domain_json(d).merge(ministries: (ministries[d.id] || []).map { |m| ministry_json(m) })
              end,
              changes: draft.changes,
              has_changes: draft.has_changes?,
              published: draft.published && version_json(draft.published),
            }
          end

          # POST /api/v1/admin/planning/domains
          def create_domain
            domain = Current.church.planning_domains.new(domain_params.except(:position))
            Spirely::PlanningDraft.place(domain, Current.church.planning_domains.active, params[:position])
            render json: domain_json(domain), status: :created
          end

          # PATCH /api/v1/admin/planning/domains/:id
          def update_domain
            domain = Current.church.planning_domains.active.find(params[:id])
            domain.assign_attributes(domain_params.except(:position))
            domain.validate!
            if params.key?(:position)
              Spirely::PlanningDraft.place(domain, Current.church.planning_domains.active, params[:position])
            else
              domain.save!
            end
            render json: domain_json(domain)
          end

          # DELETE /api/v1/admin/planning/domains/:id
          def destroy_domain
            domain = Current.church.planning_domains.active.find(params[:id])
            if domain.ministries.active.exists?
              return render json: { error: "Move or delete this domain's ministries first.", code: "domain_not_empty" },
                            status: :unprocessable_entity
            end

            draft.remove!(domain)
            Spirely::PlanningDraft.close_gap(Current.church.planning_domains.active)
            head :no_content
          end

          # POST /api/v1/admin/planning/ministries
          def create_ministry
            ministry = Current.church.planning_ministries.new(ministry_params.except(:position))
            ministry.domain = Current.church.planning_domains.active.find_by(id: params[:domain_id])
            unless ministry.domain
              return render json: { error: "Pick one of this church's domains.", code: "validation_error" },
                            status: :unprocessable_entity
            end

            ministry.validate!
            Spirely::PlanningDraft.place(ministry, ministry.domain.ministries.active, params[:position])
            render json: ministry_json(ministry), status: :created
          end

          # PATCH /api/v1/admin/planning/ministries/:id
          # domain_id and position together move it; position alone reorders.
          def update_ministry
            ministry = Current.church.planning_ministries.active.find(params[:id])
            old_domain = ministry.domain
            ministry.assign_attributes(ministry_params.except(:position, :domain_id))
            if params.key?(:domain_id)
              ministry.domain = Current.church.planning_domains.active.find(params[:domain_id])
            end
            ministry.validate!

            ActiveRecord::Base.transaction do
              if params.key?(:position) || ministry.domain_id != old_domain.id
                Spirely::PlanningDraft.place(ministry, ministry.domain.ministries.active, params[:position])
                Spirely::PlanningDraft.close_gap(old_domain.ministries.active) if ministry.domain_id != old_domain.id
              else
                ministry.save!
              end
            end
            render json: ministry_json(ministry.reload)
          end

          # DELETE /api/v1/admin/planning/ministries/:id
          def destroy_ministry
            ministry = Current.church.planning_ministries.active.find(params[:id])
            draft.remove!(ministry)
            Spirely::PlanningDraft.close_gap(ministry.domain.ministries.active)
            head :no_content
          end

          # POST /api/v1/admin/planning/publish
          def publish
            version = draft.publish!(account: Current.account, note: params[:note])
            render json: version_json(version), status: :created
          end

          # POST /api/v1/admin/planning/discard
          def discard
            draft.discard!
            render json: { ok: true }
          end

          # GET /api/v1/admin/planning/versions
          def versions
            list = Current.church.planning_versions.newest_first.includes(:published_by)
            render json: list.map { |v| version_json(v) }
          end

          private

          def draft
            @draft ||= Spirely::PlanningDraft.new(Current.church)
          end

          def domain_params
            params.permit(:name, :color, :position)
          end

          def ministry_params
            params.permit(:name, :leader_person_id, :position, :domain_id)
          end

          def domain_json(domain)
            { id: domain.id, name: domain.name, color: domain.color, position: domain.position,
              draft_status: draft.domain_status(domain) }
          end

          def ministry_json(ministry)
            {
              id: ministry.id, domain_id: ministry.domain_id, name: ministry.name, position: ministry.position,
              leader: ministry.leader && { id: ministry.leader.id, name: ministry.leader.full_name },
              draft_status: draft.ministry_status(ministry),
            }
          end

          def version_json(version)
            {
              number: version.number, note: version.note, published_at: version.published_at,
              published_by: version.published_by&.name,
              domains_count: version.domains.size, ministries_count: version.ministries.size,
            }
          end
        end
      end
    end
  end
end
