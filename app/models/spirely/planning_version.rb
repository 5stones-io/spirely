module Spirely
  # A published Ministry Planning plan: what staff see until the next one.
  # `snapshot` holds the domains and ministries as they were when published
  # (Spirely::PlanningDraft#snapshot documents the shape). Never edited.
  class PlanningVersion < ApplicationRecord
    belongs_to :church
    belongs_to :published_by, class_name: "Account", foreign_key: :published_by_account_id, optional: true

    validates :number, presence: true, uniqueness: { scope: :church_id }
    validates :note, length: { maximum: 200 }

    scope :newest_first, -> { order(number: :desc) }

    def domains = snapshot.fetch("domains", [])
    def ministries = snapshot.fetch("ministries", [])
    def assignments = snapshot.fetch("assignments", [])
    def proposals = snapshot.fetch("proposals", [])
  end
end
