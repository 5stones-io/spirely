# A read-only mirror of PCO Calendar events and their dates
# (PcoCalendarSyncJob), and Ministry Planning's assignment of each event
# to a ministry. PCO has no ministry field, so assignments live here.
class CreateSpirelyCalendarEvents < ActiveRecord::Migration[7.2]
  def change
    create_table :spirely_calendar_events do |t|
      t.references :church, null: false, foreign_key: true, index: false
      t.string :pco_event_id, null: false
      t.string :name, null: false
      t.text :summary
      t.boolean :visible_in_church_center, null: false, default: false
      t.string :approval_status
      # [{ "id", "name", "group" }] from PCO's tags and tag groups.
      t.jsonb :tags, null: false, default: []
      t.datetime :removed_at
      t.datetime :pco_last_synced_at
      t.timestamps
    end
    add_index :spirely_calendar_events, %i[church_id pco_event_id], unique: true

    create_table :spirely_calendar_event_instances do |t|
      t.references :church, null: false, foreign_key: true, index: false
      t.references :calendar_event, null: false, foreign_key: { to_table: :spirely_calendar_events }
      t.string :pco_instance_id, null: false
      t.datetime :starts_at, null: false
      t.datetime :ends_at
      t.boolean :all_day, null: false, default: false
      t.boolean :canceled, null: false, default: false
      t.string :location
      t.string :recurrence
      t.datetime :removed_at
      t.timestamps
    end
    add_index :spirely_calendar_event_instances, %i[church_id pco_instance_id], unique: true
    add_index :spirely_calendar_event_instances, %i[church_id starts_at]

    create_table :spirely_planning_assignments do |t|
      t.references :church, null: false, foreign_key: true
      t.references :calendar_event, null: false, foreign_key: { to_table: :spirely_calendar_events },
                                    index: { unique: true }
      t.references :ministry, null: false, foreign_key: { to_table: :spirely_planning_ministries }
      t.timestamps
    end

    add_column :spirely_sync_settings, :calendar_last_synced_at, :datetime
    add_column :spirely_sync_settings, :calendar_access_denied_at, :datetime
  end
end
