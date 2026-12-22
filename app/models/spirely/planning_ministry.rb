module Spirely
  # One lane on the Ministry Planning timeline (e.g. "Men's Ministry"),
  # inside a domain, optionally with a leader. Part of the draft plan: see
  # Spirely::PlanningDraft.
  class PlanningMinistry < ApplicationRecord
    belongs_to :church
    belongs_to :domain, class_name: "Spirely::PlanningDomain", inverse_of: :ministries
    belongs_to :leader, class_name: "Spirely::Person", foreign_key: :leader_person_id, optional: true
    has_many :assignments, class_name: "Spirely::PlanningAssignment", foreign_key: :ministry_id,
                           inverse_of: :ministry
    has_many :proposals, class_name: "Spirely::PlanningProposal", foreign_key: :ministry_id,
                         inverse_of: :ministry

    normalizes :name, with: ->(n) { n.to_s.strip }

    validates :name, presence: true, length: { maximum: 80 }
    validate :same_church

    scope :active, -> { where(archived_at: nil) }
    scope :ordered, -> { order(:position, :id) }

    private

    def same_church
      errors.add(:domain, "isn't one of this church's domains") if domain && domain.church_id != church_id
      return if leader_person_id.nil?
      errors.add(:leader, "isn't one of this church's people") if leader.nil? || leader.church_id != church_id
    end
  end
end
