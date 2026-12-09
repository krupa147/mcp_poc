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

ActiveRecord::Schema[8.1].define(version: 2026_12_09_120100) do
  create_table "api_keys", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.string "prefix", null: false
    t.string "key_digest", null: false
    t.integer "requests_per_minute", default: 60, null: false
    t.integer "monthly_quota"
    t.datetime "last_used_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key_digest"], name: "index_api_keys_on_key_digest", unique: true
    t.index ["prefix"], name: "index_api_keys_on_prefix", unique: true
    t.index ["user_id"], name: "index_api_keys_on_user_id"
  end

  create_table "notes", force: :cascade do |t|
    t.string "title"
    t.text "body"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.index ["user_id"], name: "index_notes_on_user_id"
  end

  create_table "usage_events", force: :cascade do |t|
    t.integer "api_key_id", null: false
    t.string "endpoint", null: false
    t.string "operation"
    t.integer "status", null: false
    t.integer "duration_ms"
    t.datetime "created_at", null: false
    t.index ["api_key_id", "created_at"], name: "index_usage_events_on_api_key_id_and_created_at"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "api_token_digest"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["api_token_digest"], name: "index_users_on_api_token_digest", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "api_keys", "users"
  add_foreign_key "notes", "users"
  add_foreign_key "usage_events", "api_keys"
end
