# Ministry Planning (module "planning"): a church's ministries grouped into
# domains, shown as lanes on a planning timeline.
#
# - The domain and ministry rows are the draft that admins edit. Staff see
#   the latest published version, a snapshot of those rows
#   (Spirely::PlanningDraft), so publishing is one insert and every past
#   version stays readable.
# - Deleting a domain or ministry that was published sets archived_at, so a
#   draft can be discarded back to it; one that was never published is
#   deleted outright.
class CreateSpirelyPlanning < ActiveRecord::Migration[7.2]
  def change
    create_table :spirely_planning_domains do |t|
      t.references :church, null: false, foreign_key: true
      t.string :name, null: false
      t.string :color, null: false
      t.integer :position, null: false, default: 0
      t.datetime :archived_at
      t.timestamps
    end

    create_table :spirely_planning_ministries do |t|
      t.references :church, null: false, foreign_key: true
      t.references :domain, null: false, foreign_key: { to_table: :spirely_planning_domains }
      t.references :leader_person, foreign_key: { to_table: :spirely_people, on_delete: :nullify }
      t.string :name, null: false
      t.integer :position, null: false, default: 0
      t.datetime :archived_at
      t.timestamps
    end

    create_table :spirely_planning_versions do |t|
      t.references :church, null: false, foreign_key: true
      t.integer :number, null: false
      t.jsonb :snapshot, null: false, default: {}
      t.string :note
      t.references :published_by_account, foreign_key: { to_table: :accounts, on_delete: :nullify }
      t.datetime :published_at, null: false
      t.datetime :created_at, null: false
      t.index [:church_id, :number], unique: true
    end
  end
end
