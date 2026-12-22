# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_12_21_000003) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pgcrypto"
  enable_extension "plpgsql"

  create_table "account_email_auth_keys", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "deadline", null: false
    t.datetime "email_last_sent", default: -> { "CURRENT_TIMESTAMP" }, null: false
  end

  create_table "account_lockouts", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "deadline", null: false
    t.datetime "email_last_sent"
  end

  create_table "account_login_failures", force: :cascade do |t|
    t.integer "number", default: 1, null: false
  end

  create_table "accounts", force: :cascade do |t|
    t.string "email", null: false
    t.string "phone"
    t.boolean "admin", default: false, null: false
    t.integer "status_id", default: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "first_name"
    t.string "last_name"
    t.index ["email"], name: "index_accounts_on_email", unique: true, where: "(status_id <> 3)"
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "churches", force: :cascade do |t|
    t.string "slug", null: false
    t.string "name", null: false
    t.string "enabled_modules", default: [], null: false, array: true
    t.string "status", default: "pending", null: false
    t.boolean "session_recording_enabled", default: false, null: false
    t.boolean "role_preview_enabled", default: false, null: false
    t.string "public_site_theme", default: "default", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "display_name"
    t.string "logo_shape", default: "circle", null: false
    t.boolean "family_posts_moderation_enabled", default: false, null: false
    t.string "disabled_features", default: [], null: false, array: true
    t.index ["slug"], name: "index_churches_on_slug", unique: true
  end

  create_table "custom_domains", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "hostname", null: false
    t.datetime "verified_at"
    t.string "verification_token", null: false
    t.boolean "primary", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "modules", array: true
    t.string "display_name"
    t.string "logo_shape"
    t.index ["church_id"], name: "index_custom_domains_on_church_id"
    t.index ["hostname"], name: "index_custom_domains_on_hostname", unique: true
  end

  create_table "memberships", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "church_id", null: false
    t.string "role", default: "family", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "staff", default: false, null: false
    t.boolean "kudos_helper", default: false, null: false
    t.boolean "pastor", default: false, null: false
    t.index ["account_id", "church_id"], name: "index_memberships_on_account_id_and_church_id", unique: true
    t.index ["church_id"], name: "index_memberships_on_church_id"
  end

  create_table "spirely_attendances", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "person_id", null: false
    t.string "pco_check_in_id", null: false
    t.string "pco_event_id", null: false
    t.string "event_name", null: false
    t.string "pco_location_id"
    t.string "location_name"
    t.datetime "checked_in_at", null: false
    t.datetime "checked_out_at"
    t.string "kind", null: false
    t.boolean "one_time_guest", default: false, null: false
    t.text "medical_notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "location_id"
    t.string "pco_event_time_id"
    t.datetime "event_time_starts_at"
    t.string "event_time_name"
    t.integer "event_time_day_of_week"
    t.integer "event_time_hour"
    t.integer "event_time_minute"
    t.datetime "event_time_shows_at"
    t.string "security_code"
    t.index ["church_id", "pco_check_in_id"], name: "index_spirely_attendances_on_church_id_and_pco_check_in_id", unique: true
    t.index ["church_id", "pco_event_time_id"], name: "index_spirely_attendances_on_church_id_and_pco_event_time_id"
    t.index ["location_id"], name: "index_spirely_attendances_on_location_id"
    t.index ["person_id", "pco_event_id", "checked_in_at"], name: "index_attendances_on_person_event_checkin"
  end

  create_table "spirely_calendar_event_instances", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "calendar_event_id", null: false
    t.string "pco_instance_id", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at"
    t.boolean "all_day", default: false, null: false
    t.boolean "canceled", default: false, null: false
    t.string "location"
    t.string "recurrence"
    t.datetime "removed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["calendar_event_id"], name: "index_spirely_calendar_event_instances_on_calendar_event_id"
    t.index ["church_id", "pco_instance_id"], name: "idx_on_church_id_pco_instance_id_2c793863a2", unique: true
    t.index ["church_id", "starts_at"], name: "idx_on_church_id_starts_at_434f590c50"
  end

  create_table "spirely_calendar_events", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "pco_event_id", null: false
    t.string "name", null: false
    t.text "summary"
    t.boolean "visible_in_church_center", default: false, null: false
    t.string "approval_status"
    t.jsonb "tags", default: [], null: false
    t.datetime "removed_at"
    t.datetime "pco_last_synced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "pco_event_id"], name: "index_spirely_calendar_events_on_church_id_and_pco_event_id", unique: true
  end

  create_table "spirely_children", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "family_id", null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.date "birthdate"
    t.text "notes"
    t.integer "grade"
    t.string "pco_person_id"
    t.datetime "pco_last_synced_at"
    t.uuid "public_id", default: -> { "gen_random_uuid()" }, null: false
    t.text "allergens", default: [], null: false, array: true
    t.text "allergy_notes"
    t.datetime "allergy_updated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "ministry_interests", default: [], null: false, array: true
    t.datetime "ministry_interests_updated_at"
    t.bigint "ministry_interests_updated_by_id"
    t.string "ministry_interests_updated_by_role"
    t.boolean "no_photos", default: false, null: false
    t.index ["church_id"], name: "index_spirely_children_on_church_id"
    t.index ["family_id"], name: "index_spirely_children_on_family_id"
    t.index ["ministry_interests_updated_by_id"], name: "index_spirely_children_on_ministry_interests_updated_by_id"
    t.index ["pco_person_id"], name: "index_spirely_children_on_pco_person_id"
    t.index ["public_id"], name: "index_spirely_children_on_public_id", unique: true
  end

  create_table "spirely_church_integrations", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "token_type", null: false
    t.text "access_token"
    t.text "refresh_token"
    t.string "scope"
    t.datetime "expires_at"
    t.string "pco_client_id"
    t.text "pco_client_secret"
    t.string "pco_pat_app_id"
    t.text "pco_pat_secret"
    t.string "twilio_account_sid"
    t.text "twilio_auth_token"
    t.string "twilio_from_number"
    t.datetime "twilio_verified_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id"], name: "index_spirely_church_integrations_on_church_id", unique: true
  end

  create_table "spirely_families", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "family_name"
    t.string "email"
    t.string "phone"
    t.string "address"
    t.string "primary_contact_first_name"
    t.string "primary_contact_last_name"
    t.string "pco_person_id"
    t.string "pco_household_id"
    t.boolean "pco_sync_enabled", default: true, null: false
    t.datetime "pco_last_synced_at"
    t.datetime "pco_created_at"
    t.bigint "account_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "account_id"], name: "index_spirely_families_on_church_id_and_account_id", unique: true, where: "(account_id IS NOT NULL)"
    t.index ["church_id"], name: "index_spirely_families_on_church_id"
    t.index ["email"], name: "index_spirely_families_on_email"
    t.index ["pco_household_id"], name: "index_spirely_families_on_pco_household_id"
    t.index ["pco_person_id"], name: "index_spirely_families_on_pco_person_id"
  end

  create_table "spirely_family_post_children", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "family_post_id", null: false
    t.bigint "child_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["child_id"], name: "index_spirely_family_post_children_on_child_id"
    t.index ["church_id"], name: "index_spirely_family_post_children_on_church_id"
    t.index ["family_post_id", "child_id"], name: "idx_on_family_post_id_child_id_d56afba8f7", unique: true
    t.index ["family_post_id"], name: "index_spirely_family_post_children_on_family_post_id"
  end

  create_table "spirely_family_post_prayers", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "family_post_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_spirely_family_post_prayers_on_account_id"
    t.index ["church_id"], name: "index_spirely_family_post_prayers_on_church_id"
    t.index ["family_post_id", "account_id"], name: "idx_on_family_post_id_account_id_a82500116a", unique: true
    t.index ["family_post_id"], name: "index_spirely_family_post_prayers_on_family_post_id"
  end

  create_table "spirely_family_posts", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "family_id"
    t.bigint "guardian_id"
    t.bigint "child_id"
    t.string "post_type", default: "prayer_request", null: false
    t.string "audience", default: "church", null: false
    t.string "status", null: false
    t.text "body", null: false
    t.text "rejected_reason"
    t.bigint "moderated_by_membership_id"
    t.datetime "moderated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "prayers_count", default: 0, null: false
    t.datetime "answered_at"
    t.text "answer_note"
    t.bigint "answers_post_id"
    t.bigint "author_membership_id"
    t.datetime "renewed_at"
    t.index ["answers_post_id"], name: "index_spirely_family_posts_on_answers_post_id"
    t.index ["author_membership_id"], name: "index_spirely_family_posts_on_author_membership_id"
    t.index ["church_id", "audience", "status"], name: "idx_on_church_id_audience_status_b706e82226"
    t.index ["church_id", "status"], name: "index_spirely_family_posts_on_church_id_and_status"
    t.index ["church_id"], name: "index_spirely_family_posts_on_church_id"
    t.index ["family_id"], name: "index_spirely_family_posts_on_family_id"
  end

  create_table "spirely_family_signups", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "phone", null: false
    t.string "email", null: false
    t.string "token", null: false
    t.datetime "expires_at", null: false
    t.string "status", default: "started", null: false
    t.jsonb "details", default: {}, null: false
    t.datetime "email_confirmed_at"
    t.datetime "submitted_at"
    t.bigint "matched_family_id"
    t.bigint "family_id"
    t.bigint "invitation_id"
    t.bigint "reviewed_by_account_id"
    t.datetime "reviewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "status"], name: "index_spirely_family_signups_on_church_id_and_status"
    t.index ["church_id"], name: "index_spirely_family_signups_on_church_id"
    t.index ["family_id"], name: "index_spirely_family_signups_on_family_id"
    t.index ["invitation_id"], name: "index_spirely_family_signups_on_invitation_id"
    t.index ["matched_family_id"], name: "index_spirely_family_signups_on_matched_family_id"
    t.index ["reviewed_by_account_id"], name: "index_spirely_family_signups_on_reviewed_by_account_id"
    t.index ["token"], name: "index_spirely_family_signups_on_token", unique: true
  end

  create_table "spirely_feedbacks", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "account_id"
    t.bigint "family_id"
    t.bigint "task_id"
    t.string "sender_role", null: false
    t.string "category", null: false
    t.string "tone"
    t.string "about"
    t.text "body", null: false
    t.string "status", default: "new", null: false
    t.text "staff_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_spirely_feedbacks_on_account_id"
    t.index ["church_id", "status", "created_at"], name: "index_spirely_feedbacks_on_church_id_and_status_and_created_at"
    t.index ["church_id"], name: "index_spirely_feedbacks_on_church_id"
    t.index ["family_id"], name: "index_spirely_feedbacks_on_family_id"
    t.index ["task_id"], name: "index_spirely_feedbacks_on_task_id"
  end

  create_table "spirely_group_applications", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "group_id", null: false
    t.bigint "person_id", null: false
    t.string "pco_application_id", null: false
    t.string "status", null: false
    t.datetime "applied_at"
    t.text "message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "pco_application_id"], name: "idx_on_church_id_pco_application_id_6fd0183e79", unique: true
    t.index ["church_id"], name: "index_spirely_group_applications_on_church_id"
    t.index ["group_id"], name: "index_spirely_group_applications_on_group_id"
    t.index ["person_id"], name: "index_spirely_group_applications_on_person_id"
  end

  create_table "spirely_group_attendances", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "group_event_id", null: false
    t.bigint "person_id", null: false
    t.boolean "attended", default: false, null: false
    t.string "role"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id"], name: "index_spirely_group_attendances_on_church_id"
    t.index ["group_event_id", "person_id"], name: "idx_on_group_event_id_person_id_74e3622495", unique: true
    t.index ["group_event_id"], name: "index_spirely_group_attendances_on_group_event_id"
    t.index ["person_id"], name: "index_spirely_group_attendances_on_person_id"
  end

  create_table "spirely_group_events", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "group_id", null: false
    t.string "pco_event_id", null: false
    t.string "name"
    t.datetime "starts_at", null: false
    t.datetime "ends_at"
    t.boolean "canceled", default: false, null: false
    t.datetime "removed_at"
    t.datetime "attendance_synced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "pco_event_id"], name: "index_spirely_group_events_on_church_id_and_pco_event_id", unique: true
    t.index ["church_id"], name: "index_spirely_group_events_on_church_id"
    t.index ["group_id", "starts_at"], name: "index_spirely_group_events_on_group_id_and_starts_at"
    t.index ["group_id"], name: "index_spirely_group_events_on_group_id"
  end

  create_table "spirely_group_memberships", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "group_id", null: false
    t.bigint "person_id", null: false
    t.string "pco_membership_id", null: false
    t.string "role", default: "member", null: false
    t.datetime "joined_at"
    t.datetime "left_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "head_leader", default: false, null: false
    t.index ["church_id", "pco_membership_id"], name: "idx_on_church_id_pco_membership_id_ed14445c1f", unique: true
    t.index ["church_id"], name: "index_spirely_group_memberships_on_church_id"
    t.index ["group_id"], name: "index_spirely_group_memberships_on_group_id"
    t.index ["group_id"], name: "index_spirely_group_memberships_one_head_leader", unique: true, where: "head_leader"
    t.index ["person_id"], name: "index_spirely_group_memberships_on_person_id"
  end

  create_table "spirely_group_nudge_notes", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "group_nudge_id", null: false
    t.bigint "author_account_id"
    t.string "author_name"
    t.text "body"
    t.string "outcome"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_account_id"], name: "index_spirely_group_nudge_notes_on_author_account_id"
    t.index ["church_id"], name: "index_spirely_group_nudge_notes_on_church_id"
    t.index ["group_nudge_id"], name: "index_spirely_group_nudge_notes_on_group_nudge_id"
  end

  create_table "spirely_group_nudges", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "group_id", null: false
    t.bigint "person_id", null: false
    t.string "reason", default: "attendance_drop", null: false
    t.jsonb "metrics", default: {}, null: false
    t.bigint "owner_person_id"
    t.datetime "resolved_at"
    t.string "resolution"
    t.bigint "resolved_by_account_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id"], name: "index_spirely_group_nudges_on_church_id"
    t.index ["group_id", "person_id"], name: "index_spirely_group_nudges_one_open_per_person", unique: true, where: "(resolved_at IS NULL)"
    t.index ["group_id"], name: "index_spirely_group_nudges_on_group_id"
    t.index ["owner_person_id"], name: "index_spirely_group_nudges_on_owner_person_id"
    t.index ["person_id"], name: "index_spirely_group_nudges_on_person_id"
    t.index ["resolved_by_account_id"], name: "index_spirely_group_nudges_on_resolved_by_account_id"
  end

  create_table "spirely_group_schedule_assignments", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "group_id", null: false
    t.date "meets_on", null: false
    t.string "job", null: false
    t.bigint "group_event_id"
    t.bigint "person_id"
    t.string "status", default: "open", null: false
    t.string "source"
    t.bigint "assigned_by_account_id"
    t.datetime "responded_at"
    t.string "token_digest"
    t.datetime "token_expires_at"
    t.datetime "notified_at"
    t.string "notify_channels", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assigned_by_account_id"], name: "idx_on_assigned_by_account_id_723c21b35d"
    t.index ["church_id"], name: "index_spirely_group_schedule_assignments_on_church_id"
    t.index ["group_event_id"], name: "index_spirely_group_schedule_assignments_on_group_event_id"
    t.index ["group_id", "meets_on", "job"], name: "index_spirely_group_schedule_slot", unique: true
    t.index ["group_id"], name: "index_spirely_group_schedule_assignments_on_group_id"
    t.index ["person_id"], name: "index_spirely_group_schedule_assignments_on_person_id"
    t.index ["token_digest"], name: "index_spirely_group_schedule_assignments_on_token_digest", unique: true
  end

  create_table "spirely_group_types", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "pco_group_type_id", null: false
    t.string "name", null: false
    t.string "color"
    t.string "audience", default: "adults", null: false
    t.datetime "removed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "pco_group_type_id"], name: "index_spirely_group_types_on_church_id_and_pco_group_type_id", unique: true
    t.index ["church_id"], name: "index_spirely_group_types_on_church_id"
  end

  create_table "spirely_groups", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "group_type_id"
    t.string "pco_group_id", null: false
    t.string "name", null: false
    t.text "description"
    t.string "schedule_text"
    t.string "location_name"
    t.string "location_address"
    t.integer "memberships_count"
    t.string "church_center_url"
    t.datetime "archived_at"
    t.datetime "removed_at"
    t.datetime "pco_last_synced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "schedule_jobs", default: ["lead", "host_home", "refreshments"], null: false, array: true
    t.integer "cadence_weekday"
    t.integer "cadence_interval_weeks", default: 1, null: false
    t.date "cadence_anchor_on"
    t.index ["church_id", "pco_group_id"], name: "index_spirely_groups_on_church_id_and_pco_group_id", unique: true
    t.index ["church_id"], name: "index_spirely_groups_on_church_id"
    t.index ["group_type_id"], name: "index_spirely_groups_on_group_type_id"
  end

  create_table "spirely_guardians", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "family_id", null: false
    t.string "first_name", null: false
    t.string "last_name"
    t.string "phone"
    t.string "email"
    t.string "relationship"
    t.string "pco_person_id"
    t.bigint "account_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "account_id"], name: "index_spirely_guardians_on_church_id_and_account_id", unique: true, where: "(account_id IS NOT NULL)"
    t.index ["church_id", "pco_person_id"], name: "index_spirely_guardians_on_church_id_and_pco_person_id", unique: true, where: "(pco_person_id IS NOT NULL)"
    t.index ["church_id"], name: "index_spirely_guardians_on_church_id"
    t.index ["family_id"], name: "index_spirely_guardians_on_family_id"
  end

  create_table "spirely_invitations", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "family_id", null: false
    t.bigint "guardian_id"
    t.string "token", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id"], name: "index_spirely_invitations_on_church_id"
    t.index ["family_id"], name: "index_spirely_invitations_on_family_id"
    t.index ["guardian_id"], name: "index_spirely_invitations_on_guardian_id"
    t.index ["token"], name: "index_spirely_invitations_on_token", unique: true
  end

  create_table "spirely_kudos_settings", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.date "earning_starts_on", null: false
    t.jsonb "rates", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "count_rehearsals", default: false, null: false
    t.boolean "leaderboards_enabled", default: false, null: false
    t.index ["church_id"], name: "index_spirely_kudos_settings_on_church_id", unique: true
  end

  create_table "spirely_locations", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "pco_location_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "pco_location_id"], name: "index_spirely_locations_on_church_id_and_pco_location_id", unique: true
  end

  create_table "spirely_people", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "pco_person_id", null: false
    t.string "first_name", null: false
    t.string "last_name"
    t.string "email"
    t.string "phone"
    t.boolean "child", default: false, null: false
    t.date "birthdate"
    t.datetime "pco_last_synced_at"
    t.string "assessment_result"
    t.datetime "assessment_synced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_checked_in_at"
    t.integer "check_in_count"
    t.boolean "kudos_leaderboard_opt_out", default: false, null: false
    t.index ["church_id", "pco_person_id"], name: "index_spirely_people_on_church_id_and_pco_person_id", unique: true
  end

  create_table "spirely_planning_assignments", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "calendar_event_id", null: false
    t.bigint "ministry_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["calendar_event_id"], name: "index_spirely_planning_assignments_on_calendar_event_id", unique: true
    t.index ["church_id"], name: "index_spirely_planning_assignments_on_church_id"
    t.index ["ministry_id"], name: "index_spirely_planning_assignments_on_ministry_id"
  end

  create_table "spirely_planning_domains", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "name", null: false
    t.string "color", null: false
    t.integer "position", default: 0, null: false
    t.datetime "archived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id"], name: "index_spirely_planning_domains_on_church_id"
  end

  create_table "spirely_planning_ministries", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "domain_id", null: false
    t.bigint "leader_person_id"
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "archived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id"], name: "index_spirely_planning_ministries_on_church_id"
    t.index ["domain_id"], name: "index_spirely_planning_ministries_on_domain_id"
    t.index ["leader_person_id"], name: "index_spirely_planning_ministries_on_leader_person_id"
  end

  create_table "spirely_planning_proposals", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "ministry_id"
    t.bigint "calendar_event_id"
    t.string "name", null: false
    t.string "kind", default: "event", null: false
    t.string "status", default: "tentative", null: false
    t.date "starts_on", null: false
    t.date "ends_on"
    t.string "time_note"
    t.text "note"
    t.boolean "for_families", default: false, null: false
    t.datetime "archived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["calendar_event_id"], name: "index_spirely_planning_proposals_on_calendar_event_id"
    t.index ["church_id", "starts_on"], name: "index_spirely_planning_proposals_on_church_id_and_starts_on"
    t.index ["church_id"], name: "index_spirely_planning_proposals_on_church_id"
    t.index ["ministry_id"], name: "index_spirely_planning_proposals_on_ministry_id"
  end

  create_table "spirely_planning_versions", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.integer "number", null: false
    t.jsonb "snapshot", default: {}, null: false
    t.string "note"
    t.bigint "published_by_account_id"
    t.datetime "published_at", null: false
    t.datetime "created_at", null: false
    t.index ["church_id", "number"], name: "index_spirely_planning_versions_on_church_id_and_number", unique: true
    t.index ["church_id"], name: "index_spirely_planning_versions_on_church_id"
    t.index ["published_by_account_id"], name: "index_spirely_planning_versions_on_published_by_account_id"
  end

  create_table "spirely_points_entries", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "person_id", null: false
    t.integer "points", null: false
    t.string "source", null: false
    t.string "source_type"
    t.bigint "source_id"
    t.text "note"
    t.bigint "awarded_by_account_id"
    t.string "awarded_by_name"
    t.date "occurred_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "details"
    t.index ["awarded_by_account_id"], name: "index_spirely_points_entries_on_awarded_by_account_id"
    t.index ["church_id", "occurred_on"], name: "index_spirely_points_entries_on_church_id_and_occurred_on"
    t.index ["church_id"], name: "index_spirely_points_entries_on_church_id"
    t.index ["person_id", "occurred_on"], name: "index_spirely_points_entries_on_person_id_and_occurred_on"
    t.index ["person_id"], name: "index_spirely_points_entries_on_person_id"
    t.index ["source_type", "source_id", "person_id"], name: "index_spirely_points_entries_one_per_source", unique: true, where: "(source_id IS NOT NULL)"
  end

  create_table "spirely_promo_codes", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "code", null: false
    t.string "label", null: false
    t.integer "points", null: false
    t.integer "max_uses"
    t.date "expires_on"
    t.datetime "turned_off_at"
    t.bigint "created_by_account_id"
    t.string "created_by_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "code"], name: "index_spirely_promo_codes_on_church_id_and_code", unique: true
    t.index ["church_id"], name: "index_spirely_promo_codes_on_church_id"
    t.index ["created_by_account_id"], name: "index_spirely_promo_codes_on_created_by_account_id"
  end

  create_table "spirely_service_plan_people", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "plan_id", null: false
    t.bigint "person_id", null: false
    t.string "pco_plan_person_id", null: false
    t.string "pco_team_id"
    t.string "team_name"
    t.string "position_name"
    t.string "status", null: false
    t.string "declined_time_ids", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "time_ids", array: true
    t.index ["church_id", "person_id"], name: "index_spirely_service_plan_people_on_church_id_and_person_id"
    t.index ["church_id"], name: "index_spirely_service_plan_people_on_church_id"
    t.index ["person_id"], name: "index_spirely_service_plan_people_on_person_id"
    t.index ["plan_id", "pco_plan_person_id"], name: "idx_on_plan_id_pco_plan_person_id_1c110c9309", unique: true
    t.index ["plan_id"], name: "index_spirely_service_plan_people_on_plan_id"
  end

  create_table "spirely_service_plan_times", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "plan_id", null: false
    t.string "pco_plan_time_id", null: false
    t.string "name"
    t.string "time_type", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.string "team_ids", array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id"], name: "index_spirely_service_plan_times_on_church_id"
    t.index ["plan_id", "pco_plan_time_id"], name: "idx_on_plan_id_pco_plan_time_id_42673c4193", unique: true
    t.index ["plan_id"], name: "index_spirely_service_plan_times_on_plan_id"
  end

  create_table "spirely_service_plans", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "service_type_id", null: false
    t.string "pco_plan_id", null: false
    t.string "title"
    t.string "series_title"
    t.string "dates"
    t.datetime "sort_date"
    t.datetime "ends_at"
    t.datetime "people_synced_at"
    t.datetime "removed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "pco_plan_id"], name: "index_spirely_service_plans_on_church_id_and_pco_plan_id", unique: true
    t.index ["church_id", "sort_date"], name: "index_spirely_service_plans_on_church_id_and_sort_date"
    t.index ["church_id"], name: "index_spirely_service_plans_on_church_id"
    t.index ["service_type_id"], name: "index_spirely_service_plans_on_service_type_id"
  end

  create_table "spirely_service_team_leaders", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "person_id", null: false
    t.string "pco_team_id", null: false
    t.string "team_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "pco_team_id", "person_id"], name: "index_spirely_service_team_leaders_unique", unique: true
    t.index ["church_id"], name: "index_spirely_service_team_leaders_on_church_id"
    t.index ["person_id"], name: "index_spirely_service_team_leaders_on_person_id"
  end

  create_table "spirely_service_types", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "pco_service_type_id", null: false
    t.string "name", null: false
    t.datetime "removed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "pco_service_type_id"], name: "idx_on_church_id_pco_service_type_id_36903e8659", unique: true
    t.index ["church_id"], name: "index_spirely_service_types_on_church_id"
  end

  create_table "spirely_shout_outs", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "from_account_id"
    t.bigint "from_person_id"
    t.string "from_name", null: false
    t.bigint "to_person_id", null: false
    t.text "message", null: false
    t.string "visibility", default: "public", null: false
    t.integer "points", default: 0, null: false
    t.string "points_from"
    t.bigint "points_entry_id"
    t.datetime "hidden_at"
    t.string "hidden_by_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "created_at"], name: "index_spirely_shout_outs_on_church_id_and_created_at"
    t.index ["church_id"], name: "index_spirely_shout_outs_on_church_id"
    t.index ["from_account_id", "created_at"], name: "index_spirely_shout_outs_on_from_account_id_and_created_at"
    t.index ["from_account_id"], name: "index_spirely_shout_outs_on_from_account_id"
    t.index ["from_person_id"], name: "index_spirely_shout_outs_on_from_person_id"
    t.index ["points_entry_id"], name: "index_spirely_shout_outs_on_points_entry_id"
    t.index ["to_person_id"], name: "index_spirely_shout_outs_on_to_person_id"
  end

  create_table "spirely_staff_invitations", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "token", null: false
    t.string "invited_first_name"
    t.string "invited_email"
    t.string "invited_phone"
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "invited_last_name"
    t.index ["church_id"], name: "index_spirely_staff_invitations_on_church_id"
    t.index ["token"], name: "index_spirely_staff_invitations_on_token", unique: true
  end

  create_table "spirely_store_codes", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "item_id", null: false
    t.string "code", null: false
    t.bigint "order_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id"], name: "index_spirely_store_codes_on_church_id"
    t.index ["item_id", "code"], name: "index_spirely_store_codes_on_item_id_and_code", unique: true
    t.index ["item_id", "order_id"], name: "index_spirely_store_codes_on_item_id_and_order_id"
    t.index ["item_id"], name: "index_spirely_store_codes_on_item_id"
    t.index ["order_id"], name: "index_spirely_store_codes_on_order_id"
  end

  create_table "spirely_store_items", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "points", null: false
    t.string "kind", default: "physical", null: false
    t.integer "stock"
    t.text "instructions"
    t.integer "per_person_limit"
    t.string "audience", default: "everyone", null: false
    t.datetime "hidden_at"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "position"], name: "index_spirely_store_items_on_church_id_and_position"
    t.index ["church_id"], name: "index_spirely_store_items_on_church_id"
  end

  create_table "spirely_store_orders", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "person_id", null: false
    t.bigint "item_id", null: false
    t.integer "quantity", default: 1, null: false
    t.integer "points", null: false
    t.string "status", null: false
    t.string "channel", null: false
    t.bigint "placed_by_account_id"
    t.string "placed_by_name"
    t.datetime "fulfilled_at"
    t.string "fulfilled_by_name"
    t.datetime "cancelled_at"
    t.string "cancelled_by_name"
    t.bigint "refund_entry_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "status", "created_at"], name: "idx_on_church_id_status_created_at_32f79c164b"
    t.index ["church_id"], name: "index_spirely_store_orders_on_church_id"
    t.index ["item_id"], name: "index_spirely_store_orders_on_item_id"
    t.index ["person_id"], name: "index_spirely_store_orders_on_person_id"
    t.index ["placed_by_account_id"], name: "index_spirely_store_orders_on_placed_by_account_id"
    t.index ["refund_entry_id"], name: "index_spirely_store_orders_on_refund_entry_id"
  end

  create_table "spirely_survey_responses", force: :cascade do |t|
    t.bigint "survey_id", null: false
    t.jsonb "answers", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["survey_id"], name: "index_spirely_survey_responses_on_survey_id"
  end

  create_table "spirely_surveys", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "slug", null: false
    t.string "title", null: false
    t.text "intro"
    t.text "thanks"
    t.string "home_blurb"
    t.jsonb "questions", default: [], null: false
    t.string "status", default: "open", null: false
    t.boolean "show_on_home", default: true, null: false
    t.datetime "opened_at"
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "slug"], name: "index_spirely_surveys_on_church_id_and_slug", unique: true
    t.index ["church_id"], name: "index_spirely_surveys_on_church_id"
  end

  create_table "spirely_sync_settings", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.boolean "inbound_people_sync", default: true, null: false
    t.boolean "outbound_people_sync", default: false, null: false
    t.integer "sync_frequency_hours", default: 6, null: false
    t.string "conflict_resolution", default: "pco_wins", null: false
    t.datetime "last_synced_at"
    t.string "pco_ministry_tag"
    t.boolean "auto_sync_enabled", default: false, null: false
    t.jsonb "pco_kids_service_types", default: [], null: false
    t.jsonb "pco_event_tags", default: [], null: false
    t.string "pco_assessment_field_id"
    t.string "pco_assessment_field_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "groups_last_synced_at"
    t.datetime "groups_access_denied_at"
    t.datetime "services_last_synced_at"
    t.datetime "services_access_denied_at"
    t.datetime "checkins_history_synced_at"
    t.datetime "calendar_last_synced_at"
    t.datetime "calendar_access_denied_at"
    t.index ["church_id"], name: "index_spirely_sync_settings_on_church_id", unique: true
  end

  create_table "spirely_tasks", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "title", null: false
    t.text "description"
    t.string "status", default: "not_started", null: false
    t.date "due_date"
    t.bigint "assignee_membership_id"
    t.bigint "created_by_membership_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "recurrence_rule", default: "none", null: false
    t.integer "recurrence_interval"
    t.string "recurrence_mode"
    t.uuid "recurrence_series_id"
    t.datetime "completed_at"
    t.datetime "next_occurrence_generated_at"
    t.boolean "sync_to_pco", default: false, null: false
    t.bigint "time_category_id"
    t.index ["assignee_membership_id"], name: "index_spirely_tasks_on_assignee_membership_id"
    t.index ["church_id", "status"], name: "index_spirely_tasks_on_church_id_and_status"
    t.index ["church_id"], name: "index_spirely_tasks_on_church_id"
    t.index ["recurrence_mode", "next_occurrence_generated_at", "due_date"], name: "index_spirely_tasks_on_absolute_recurrence_sweep"
    t.index ["recurrence_series_id"], name: "index_spirely_tasks_on_recurrence_series_id"
    t.index ["time_category_id"], name: "index_spirely_tasks_on_time_category_id"
  end

  create_table "spirely_time_categories", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.datetime "archived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "code"], name: "index_spirely_time_categories_on_church_id_and_code", unique: true
    t.index ["church_id"], name: "index_spirely_time_categories_on_church_id"
  end

  create_table "spirely_time_entries", force: :cascade do |t|
    t.bigint "church_id", null: false
    t.bigint "membership_id", null: false
    t.bigint "task_id"
    t.bigint "time_category_id", null: false
    t.string "title", null: false
    t.text "description"
    t.decimal "hours", precision: 5, scale: 2, null: false
    t.date "worked_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["church_id", "worked_on"], name: "index_spirely_time_entries_on_church_id_and_worked_on"
    t.index ["church_id"], name: "index_spirely_time_entries_on_church_id"
    t.index ["membership_id", "worked_on"], name: "index_spirely_time_entries_on_membership_id_and_worked_on"
    t.index ["membership_id"], name: "index_spirely_time_entries_on_membership_id"
    t.index ["task_id"], name: "index_spirely_time_entries_on_task_id"
    t.index ["time_category_id"], name: "index_spirely_time_entries_on_time_category_id"
  end

  add_foreign_key "account_email_auth_keys", "accounts", column: "id"
  add_foreign_key "account_lockouts", "accounts", column: "id"
  add_foreign_key "account_login_failures", "accounts", column: "id"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "custom_domains", "churches"
  add_foreign_key "memberships", "accounts"
  add_foreign_key "memberships", "churches"
  add_foreign_key "spirely_attendances", "churches"
  add_foreign_key "spirely_attendances", "spirely_locations", column: "location_id"
  add_foreign_key "spirely_attendances", "spirely_people", column: "person_id"
  add_foreign_key "spirely_calendar_event_instances", "churches"
  add_foreign_key "spirely_calendar_event_instances", "spirely_calendar_events", column: "calendar_event_id"
  add_foreign_key "spirely_calendar_events", "churches"
  add_foreign_key "spirely_children", "accounts", column: "ministry_interests_updated_by_id", on_delete: :nullify
  add_foreign_key "spirely_children", "churches"
  add_foreign_key "spirely_children", "spirely_families", column: "family_id"
  add_foreign_key "spirely_church_integrations", "churches"
  add_foreign_key "spirely_families", "accounts", on_delete: :nullify
  add_foreign_key "spirely_families", "churches"
  add_foreign_key "spirely_family_post_children", "churches"
  add_foreign_key "spirely_family_post_children", "spirely_children", column: "child_id", on_delete: :cascade
  add_foreign_key "spirely_family_post_children", "spirely_family_posts", column: "family_post_id", on_delete: :cascade
  add_foreign_key "spirely_family_post_prayers", "accounts", on_delete: :cascade
  add_foreign_key "spirely_family_post_prayers", "churches"
  add_foreign_key "spirely_family_post_prayers", "spirely_family_posts", column: "family_post_id", on_delete: :cascade
  add_foreign_key "spirely_family_posts", "churches"
  add_foreign_key "spirely_family_posts", "memberships", column: "author_membership_id", on_delete: :nullify
  add_foreign_key "spirely_family_posts", "memberships", column: "moderated_by_membership_id", on_delete: :nullify
  add_foreign_key "spirely_family_posts", "spirely_children", column: "child_id", on_delete: :nullify
  add_foreign_key "spirely_family_posts", "spirely_families", column: "family_id"
  add_foreign_key "spirely_family_posts", "spirely_family_posts", column: "answers_post_id", on_delete: :nullify
  add_foreign_key "spirely_family_posts", "spirely_guardians", column: "guardian_id", on_delete: :nullify
  add_foreign_key "spirely_family_signups", "accounts", column: "reviewed_by_account_id", on_delete: :nullify
  add_foreign_key "spirely_family_signups", "churches"
  add_foreign_key "spirely_family_signups", "spirely_families", column: "family_id", on_delete: :nullify
  add_foreign_key "spirely_family_signups", "spirely_families", column: "matched_family_id", on_delete: :nullify
  add_foreign_key "spirely_family_signups", "spirely_invitations", column: "invitation_id", on_delete: :nullify
  add_foreign_key "spirely_feedbacks", "accounts", on_delete: :nullify
  add_foreign_key "spirely_feedbacks", "churches"
  add_foreign_key "spirely_feedbacks", "spirely_families", column: "family_id", on_delete: :nullify
  add_foreign_key "spirely_feedbacks", "spirely_tasks", column: "task_id", on_delete: :nullify
  add_foreign_key "spirely_group_applications", "churches"
  add_foreign_key "spirely_group_applications", "spirely_groups", column: "group_id"
  add_foreign_key "spirely_group_applications", "spirely_people", column: "person_id"
  add_foreign_key "spirely_group_attendances", "churches"
  add_foreign_key "spirely_group_attendances", "spirely_group_events", column: "group_event_id"
  add_foreign_key "spirely_group_attendances", "spirely_people", column: "person_id"
  add_foreign_key "spirely_group_events", "churches"
  add_foreign_key "spirely_group_events", "spirely_groups", column: "group_id"
  add_foreign_key "spirely_group_memberships", "churches"
  add_foreign_key "spirely_group_memberships", "spirely_groups", column: "group_id"
  add_foreign_key "spirely_group_memberships", "spirely_people", column: "person_id"
  add_foreign_key "spirely_group_nudge_notes", "accounts", column: "author_account_id", on_delete: :nullify
  add_foreign_key "spirely_group_nudge_notes", "churches"
  add_foreign_key "spirely_group_nudge_notes", "spirely_group_nudges", column: "group_nudge_id"
  add_foreign_key "spirely_group_nudges", "accounts", column: "resolved_by_account_id", on_delete: :nullify
  add_foreign_key "spirely_group_nudges", "churches"
  add_foreign_key "spirely_group_nudges", "spirely_groups", column: "group_id"
  add_foreign_key "spirely_group_nudges", "spirely_people", column: "owner_person_id", on_delete: :nullify
  add_foreign_key "spirely_group_nudges", "spirely_people", column: "person_id"
  add_foreign_key "spirely_group_schedule_assignments", "accounts", column: "assigned_by_account_id", on_delete: :nullify
  add_foreign_key "spirely_group_schedule_assignments", "churches"
  add_foreign_key "spirely_group_schedule_assignments", "spirely_group_events", column: "group_event_id"
  add_foreign_key "spirely_group_schedule_assignments", "spirely_groups", column: "group_id"
  add_foreign_key "spirely_group_schedule_assignments", "spirely_people", column: "person_id"
  add_foreign_key "spirely_group_types", "churches"
  add_foreign_key "spirely_groups", "churches"
  add_foreign_key "spirely_groups", "spirely_group_types", column: "group_type_id"
  add_foreign_key "spirely_guardians", "churches"
  add_foreign_key "spirely_guardians", "spirely_families", column: "family_id"
  add_foreign_key "spirely_invitations", "churches"
  add_foreign_key "spirely_invitations", "spirely_families", column: "family_id"
  add_foreign_key "spirely_invitations", "spirely_guardians", column: "guardian_id"
  add_foreign_key "spirely_kudos_settings", "churches"
  add_foreign_key "spirely_locations", "churches"
  add_foreign_key "spirely_people", "churches"
  add_foreign_key "spirely_planning_assignments", "churches"
  add_foreign_key "spirely_planning_assignments", "spirely_calendar_events", column: "calendar_event_id"
  add_foreign_key "spirely_planning_assignments", "spirely_planning_ministries", column: "ministry_id"
  add_foreign_key "spirely_planning_domains", "churches"
  add_foreign_key "spirely_planning_ministries", "churches"
  add_foreign_key "spirely_planning_ministries", "spirely_people", column: "leader_person_id", on_delete: :nullify
  add_foreign_key "spirely_planning_ministries", "spirely_planning_domains", column: "domain_id"
  add_foreign_key "spirely_planning_proposals", "churches"
  add_foreign_key "spirely_planning_proposals", "spirely_calendar_events", column: "calendar_event_id", on_delete: :nullify
  add_foreign_key "spirely_planning_proposals", "spirely_planning_ministries", column: "ministry_id"
  add_foreign_key "spirely_planning_versions", "accounts", column: "published_by_account_id", on_delete: :nullify
  add_foreign_key "spirely_planning_versions", "churches"
  add_foreign_key "spirely_points_entries", "accounts", column: "awarded_by_account_id", on_delete: :nullify
  add_foreign_key "spirely_points_entries", "churches"
  add_foreign_key "spirely_points_entries", "spirely_people", column: "person_id"
  add_foreign_key "spirely_promo_codes", "accounts", column: "created_by_account_id", on_delete: :nullify
  add_foreign_key "spirely_promo_codes", "churches"
  add_foreign_key "spirely_service_plan_people", "churches"
  add_foreign_key "spirely_service_plan_people", "spirely_people", column: "person_id"
  add_foreign_key "spirely_service_plan_people", "spirely_service_plans", column: "plan_id", on_delete: :cascade
  add_foreign_key "spirely_service_plan_times", "churches"
  add_foreign_key "spirely_service_plan_times", "spirely_service_plans", column: "plan_id", on_delete: :cascade
  add_foreign_key "spirely_service_plans", "churches"
  add_foreign_key "spirely_service_plans", "spirely_service_types", column: "service_type_id"
  add_foreign_key "spirely_service_team_leaders", "churches"
  add_foreign_key "spirely_service_team_leaders", "spirely_people", column: "person_id", on_delete: :cascade
  add_foreign_key "spirely_service_types", "churches"
  add_foreign_key "spirely_shout_outs", "accounts", column: "from_account_id", on_delete: :nullify
  add_foreign_key "spirely_shout_outs", "churches"
  add_foreign_key "spirely_shout_outs", "spirely_people", column: "from_person_id", on_delete: :nullify
  add_foreign_key "spirely_shout_outs", "spirely_people", column: "to_person_id"
  add_foreign_key "spirely_shout_outs", "spirely_points_entries", column: "points_entry_id", on_delete: :nullify
  add_foreign_key "spirely_staff_invitations", "churches"
  add_foreign_key "spirely_store_codes", "churches"
  add_foreign_key "spirely_store_codes", "spirely_store_items", column: "item_id", on_delete: :cascade
  add_foreign_key "spirely_store_codes", "spirely_store_orders", column: "order_id"
  add_foreign_key "spirely_store_items", "churches"
  add_foreign_key "spirely_store_orders", "accounts", column: "placed_by_account_id", on_delete: :nullify
  add_foreign_key "spirely_store_orders", "churches"
  add_foreign_key "spirely_store_orders", "spirely_people", column: "person_id"
  add_foreign_key "spirely_store_orders", "spirely_points_entries", column: "refund_entry_id", on_delete: :nullify
  add_foreign_key "spirely_store_orders", "spirely_store_items", column: "item_id"
  add_foreign_key "spirely_survey_responses", "spirely_surveys", column: "survey_id", on_delete: :cascade
  add_foreign_key "spirely_surveys", "churches"
  add_foreign_key "spirely_sync_settings", "churches"
  add_foreign_key "spirely_tasks", "churches"
  add_foreign_key "spirely_tasks", "memberships", column: "assignee_membership_id", on_delete: :nullify
  add_foreign_key "spirely_tasks", "memberships", column: "created_by_membership_id", on_delete: :nullify
  add_foreign_key "spirely_tasks", "spirely_time_categories", column: "time_category_id"
  add_foreign_key "spirely_time_categories", "churches"
  add_foreign_key "spirely_time_entries", "churches"
  add_foreign_key "spirely_time_entries", "memberships"
  add_foreign_key "spirely_time_entries", "spirely_tasks", column: "task_id", on_delete: :nullify
  add_foreign_key "spirely_time_entries", "spirely_time_categories", column: "time_category_id"
end
