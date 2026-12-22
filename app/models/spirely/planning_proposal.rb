module Spirely
  # Ministry Planning: something planned in Spirely before it's in PCO —
  # an event (tentative or confirmed), a cancelled meeting ("No Royal
  # Rangers, VBS week") or a notice ("First day of school"). Dates only:
  # times are a free-text note, since plans rarely have exact times. No
  # ministry means church-wide. Part of the draft plan: see
  # Spirely::PlanningDraft.
  class PlanningProposal < ApplicationRecord
    KINDS = %w[event cancellation notice].freeze
    STATUSES = %w[tentative confirmed].freeze
    # The fields the draft compares and a snapshot keeps.
    FIELDS = %w[ministry_id calendar_event_id name kind status starts_on ends_on time_note note for_families].freeze

    belongs_to :church
    belongs_to :ministry, class_name: "Spirely::PlanningMinistry", optional: true
    belongs_to :calendar_event, class_name: "Spirely::CalendarEvent", optional: true

    normalizes :name, with: ->(n) { n.to_s.strip }
    normalizes :time_note, :note, with: ->(t) { t.to_s.strip.presence }

    validates :name, presence: true, length: { maximum: 120 }
    validates :kind, inclusion: { in: KINDS }
    validates :status, inclusion: { in: STATUSES }
    validates :starts_on, presence: true
    validates :time_note, length: { maximum: 120 }
    validates :note, length: { maximum: 500 }
    validate :ends_after_start
    validate :same_church

    scope :active, -> { where(archived_at: nil) }
    scope :ordered, -> { order(:starts_on, :name, :id) }
    # Overlapping from..to (either may be nil).
    scope :between, lambda { |from, to|
      rel = all
      rel = rel.where("COALESCE(ends_on, starts_on) >= ?", from) if from
      rel = rel.where("starts_on <= ?", to) if to
      rel
    }

    # As the snapshot keeps it: strings for dates, so it compares with JSON.
    def snapshot_attributes
      FIELDS.to_h do |f|
        value = public_send(f)
        [f, value.is_a?(Date) ? value.iso8601 : value]
      end.merge("id" => id)
    end

    private

    def ends_after_start
      errors.add(:ends_on, "can't be before the start") if starts_on && ends_on && ends_on < starts_on
    end

    def same_church
      errors.add(:ministry, "isn't one of this church's ministries") if ministry && ministry.church_id != church_id
      return unless calendar_event && calendar_event.church_id != church_id
      errors.add(:calendar_event, "isn't one of this church's events")
    end
  end
end
