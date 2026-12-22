# Ministry Planning: events planned in Spirely before they're in PCO
# (tentative or confirmed), plus planned cancellations and notices. Part
# of the draft plan, like the ministries. calendar_event links one to its
# PCO event once it's on the calendar.
class CreateSpirelyPlanningProposals < ActiveRecord::Migration[7.2]
  def change
    create_table :spirely_planning_proposals do |t|
      t.references :church, null: false, foreign_key: true
      t.references :ministry, foreign_key: { to_table: :spirely_planning_ministries }
      t.references :calendar_event, foreign_key: { to_table: :spirely_calendar_events, on_delete: :nullify }
      t.string :name, null: false
      t.string :kind, null: false, default: "event"
      t.string :status, null: false, default: "tentative"
      t.date :starts_on, null: false
      t.date :ends_on
      t.string :time_note
      t.text :note
      t.boolean :for_families, null: false, default: false
      t.datetime :archived_at
      t.timestamps
    end
    add_index :spirely_planning_proposals, %i[church_id starts_on]
  end
end
