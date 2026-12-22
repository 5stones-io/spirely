module Spirely
  # A group of ministries on the Ministry Planning timeline (e.g. "Next
  # Gen"), with the color its lanes are drawn in. Part of the draft plan:
  # see Spirely::PlanningDraft.
  class PlanningDomain < ApplicationRecord
    belongs_to :church
    has_many :ministries, class_name: "Spirely::PlanningMinistry", foreign_key: :domain_id,
                          inverse_of: :domain, dependent: :destroy

    normalizes :name, with: ->(n) { n.to_s.strip }
    normalizes :color, with: ->(c) { c.to_s.strip.upcase }

    validates :name, presence: true, length: { maximum: 60 }
    validates :color, format: { with: /\A#[0-9A-F]{6}\z/, message: "must be a hex color like #7C5CD6" }

    scope :active, -> { where(archived_at: nil) }
    scope :ordered, -> { order(:position, :id) }
  end
end
