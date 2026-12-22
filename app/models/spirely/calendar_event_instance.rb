module Spirely
  # One date of a PCO Calendar event (PCO's EventInstance), mirrored by
  # PcoCalendarSyncJob. A cancelled date stays, with `canceled` set.
  class CalendarEventInstance < ApplicationRecord
    belongs_to :church
    belongs_to :calendar_event, class_name: "Spirely::CalendarEvent", inverse_of: :instances

    validates :pco_instance_id, presence: true, uniqueness: { scope: :church_id }
    validates :starts_at, presence: true

    scope :current, -> { where(removed_at: nil) }
  end
end
