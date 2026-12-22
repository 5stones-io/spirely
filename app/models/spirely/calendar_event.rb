module Spirely
  # A PCO Calendar event, mirrored read-only by PcoCalendarSyncJob. Its
  # dates are CalendarEventInstances. `removed_at` is set once PCO no
  # longer lists any of its dates inside the sync window; nothing is
  # hard-deleted, so Ministry Planning's assignments keep their event.
  class CalendarEvent < ApplicationRecord
    belongs_to :church
    has_many :instances, class_name: "Spirely::CalendarEventInstance", inverse_of: :calendar_event,
                         dependent: :delete_all
    has_one :planning_assignment, class_name: "Spirely::PlanningAssignment", dependent: :delete

    validates :pco_event_id, presence: true, uniqueness: { scope: :church_id }
    validates :name, presence: true

    scope :current, -> { where(removed_at: nil) }

    def tag_names = Array(tags).map { |t| t["name"] }
  end
end
