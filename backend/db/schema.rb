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

ActiveRecord::Schema[8.1].define(version: 2026_12_16_190000) do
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

  create_table "borrow_requests", force: :cascade do |t|
    t.integer "lending_item_id", null: false
    t.integer "requester_id", null: false
    t.string "status", default: "pending", null: false
    t.text "message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lending_item_id", "requester_id"], name: "index_borrow_requests_pending_once", unique: true, where: "status = 'pending'"
    t.index ["lending_item_id"], name: "index_borrow_requests_accepted_once", unique: true, where: "status = 'accepted'"
    t.index ["lending_item_id"], name: "index_borrow_requests_on_lending_item_id"
    t.index ["requester_id"], name: "index_borrow_requests_on_requester_id"
  end

  create_table "colocs", force: :cascade do |t|
    t.string "name", null: false
    t.string "address", null: false
    t.text "description"
    t.string "invite_token", null: false
    t.integer "memberships_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invite_token"], name: "index_colocs_on_invite_token", unique: true
  end

  create_table "event_cancellations", force: :cascade do |t|
    t.integer "event_id", null: false
    t.date "occurrence_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id", "occurrence_on"], name: "index_event_cancellations_on_event_id_and_occurrence_on", unique: true
    t.index ["event_id"], name: "index_event_cancellations_on_event_id"
  end

  create_table "event_reminders", force: :cascade do |t|
    t.integer "event_id", null: false
    t.integer "user_id", null: false
    t.string "source", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id", "user_id", "source"], name: "index_event_reminders_on_event_user_and_source", unique: true
    t.index ["event_id"], name: "index_event_reminders_on_event_id"
    t.index ["user_id"], name: "index_event_reminders_on_user_id"
  end

  create_table "events", force: :cascade do |t|
    t.integer "coloc_id", null: false
    t.integer "created_by_id"
    t.string "title", null: false
    t.text "notes"
    t.boolean "all_day", default: false, null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.string "recurrence", default: "none", null: false
    t.integer "weekdays", default: 0, null: false
    t.date "until_on"
    t.integer "replaces_event_id"
    t.date "replaces_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coloc_id"], name: "index_events_on_coloc_id"
    t.index ["created_by_id"], name: "index_events_on_created_by_id"
    t.index ["replaces_event_id"], name: "index_events_on_replaces_event_id"
  end

  create_table "lending_folder_hides", force: :cascade do |t|
    t.integer "coloc_id", null: false
    t.integer "lending_folder_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coloc_id", "lending_folder_id"], name: "index_lending_folder_hides_on_coloc_and_folder", unique: true
    t.index ["coloc_id"], name: "index_lending_folder_hides_on_coloc_id"
    t.index ["lending_folder_id"], name: "index_lending_folder_hides_on_lending_folder_id"
  end

  create_table "lending_folders", force: :cascade do |t|
    t.integer "coloc_id"
    t.integer "parent_id"
    t.integer "created_by_id"
    t.string "name", null: false
    t.string "name_key", null: false
    t.integer "coloc_key", default: 0, null: false
    t.integer "parent_key", default: 0, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coloc_id"], name: "index_lending_folders_on_coloc_id"
    t.index ["coloc_key", "parent_key", "name_key"], name: "index_lending_folders_on_sibling_name", unique: true
    t.index ["created_by_id"], name: "index_lending_folders_on_created_by_id"
    t.index ["parent_id"], name: "index_lending_folders_on_parent_id"
  end

  create_table "lending_items", force: :cascade do |t|
    t.integer "coloc_id", null: false
    t.integer "owner_id", null: false
    t.integer "lending_folder_id", null: false
    t.string "name", null: false
    t.text "description", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coloc_id"], name: "index_lending_items_on_coloc_id"
    t.index ["lending_folder_id"], name: "index_lending_items_on_lending_folder_id"
    t.index ["owner_id"], name: "index_lending_items_on_owner_id"
  end

  create_table "memberships", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "coloc_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "arrived_on", null: false
    t.string "color", null: false
    t.index ["coloc_id", "color"], name: "index_memberships_on_coloc_id_and_color", unique: true
    t.index ["coloc_id"], name: "index_memberships_on_coloc_id"
    t.index ["user_id", "coloc_id"], name: "index_memberships_on_user_id_and_coloc_id", unique: true
    t.index ["user_id"], name: "index_memberships_on_user_id"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.text "endpoint", null: false
    t.string "p256dh", null: false
    t.string "auth", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "reminder_deliveries", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "subject_type", null: false
    t.integer "subject_id", null: false
    t.date "occurrence_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "subject_type", "subject_id", "occurrence_on"], name: "index_reminder_deliveries_uniqueness", unique: true
    t.index ["user_id"], name: "index_reminder_deliveries_on_user_id"
  end

  create_table "rotation_members", force: :cascade do |t|
    t.integer "rotation_id", null: false
    t.integer "user_id", null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["rotation_id", "position"], name: "index_rotation_members_on_rotation_id_and_position", unique: true
    t.index ["rotation_id", "user_id"], name: "index_rotation_members_on_rotation_id_and_user_id", unique: true
    t.index ["rotation_id"], name: "index_rotation_members_on_rotation_id"
    t.index ["user_id"], name: "index_rotation_members_on_user_id"
  end

  create_table "rotations", force: :cascade do |t|
    t.integer "coloc_id", null: false
    t.string "title", null: false
    t.date "starts_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "ends_on"
    t.integer "turn_days", default: 7, null: false
    t.integer "offset_days", default: 0, null: false
    t.index ["coloc_id"], name: "index_rotations_on_coloc_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "task_completions", force: :cascade do |t|
    t.integer "task_id", null: false
    t.integer "user_id"
    t.date "occurrence_on", null: false
    t.datetime "completed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["task_id", "occurrence_on"], name: "index_task_completions_on_task_id_and_occurrence_on", unique: true
    t.index ["task_id"], name: "index_task_completions_on_task_id"
    t.index ["user_id"], name: "index_task_completions_on_user_id"
  end

  create_table "task_mutes", force: :cascade do |t|
    t.integer "task_id", null: false
    t.integer "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["task_id", "user_id"], name: "index_task_mutes_on_task_id_and_user_id", unique: true
    t.index ["task_id"], name: "index_task_mutes_on_task_id"
    t.index ["user_id"], name: "index_task_mutes_on_user_id"
  end

  create_table "tasks", force: :cascade do |t|
    t.integer "coloc_id", null: false
    t.integer "created_by_id"
    t.string "title", null: false
    t.text "notes"
    t.datetime "due_at", null: false
    t.string "recurrence", default: "none", null: false
    t.integer "weekdays", default: 0, null: false
    t.date "until_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coloc_id"], name: "index_tasks_on_coloc_id"
    t.index ["created_by_id"], name: "index_tasks_on_created_by_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.date "date_of_birth", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.string "mood"
    t.string "pronouns"
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "borrow_requests", "lending_items"
  add_foreign_key "borrow_requests", "users", column: "requester_id"
  add_foreign_key "event_cancellations", "events"
  add_foreign_key "event_reminders", "events"
  add_foreign_key "event_reminders", "users"
  add_foreign_key "events", "colocs"
  add_foreign_key "events", "events", column: "replaces_event_id"
  add_foreign_key "events", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "lending_folder_hides", "colocs"
  add_foreign_key "lending_folder_hides", "lending_folders"
  add_foreign_key "lending_folders", "colocs"
  add_foreign_key "lending_folders", "lending_folders", column: "parent_id"
  add_foreign_key "lending_folders", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "lending_items", "colocs"
  add_foreign_key "lending_items", "lending_folders"
  add_foreign_key "lending_items", "users", column: "owner_id"
  add_foreign_key "memberships", "colocs"
  add_foreign_key "memberships", "users"
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "reminder_deliveries", "users"
  add_foreign_key "rotation_members", "rotations"
  add_foreign_key "rotation_members", "users"
  add_foreign_key "rotations", "colocs"
  add_foreign_key "sessions", "users"
  add_foreign_key "task_completions", "tasks"
  add_foreign_key "task_completions", "users", on_delete: :nullify
  add_foreign_key "task_mutes", "tasks"
  add_foreign_key "task_mutes", "users"
  add_foreign_key "tasks", "colocs"
  add_foreign_key "tasks", "users", column: "created_by_id", on_delete: :nullify
end
