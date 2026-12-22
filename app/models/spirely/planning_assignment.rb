module Spirely
  # Ministry Planning: which ministry a PCO Calendar event belongs to (one
  # at most). Part of the draft plan, like the ministries: see
  # Spirely::PlanningDraft.
  class PlanningAssignment < ApplicationRecord
    belongs_to :church
    belongs_to :calendar_event, class_name: "Spirely::CalendarEvent"
    belongs_to :ministry, class_name: "Spirely::PlanningMinistry"

    validates :calendar_event_id, uniqueness: true
    validate :same_church

    private

    def same_church
      errors.add(:calendar_event, "isn't one of this church's events") if calendar_event && calendar_event.church_id != church_id
      errors.add(:ministry, "isn't one of this church's ministries") if ministry && ministry.church_id != church_id
    end
  end
end
