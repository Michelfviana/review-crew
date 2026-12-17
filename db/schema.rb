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

ActiveRecord::Schema[8.1].define(version: 2026_12_17_010000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "agent_steps", force: :cascade do |t|
    t.bigint "review_run_id", null: false
    t.string "role", null: false
    t.string "status", default: "queued", null: false
    t.jsonb "output", default: {}, null: false
    t.integer "input_tokens", default: 0, null: false
    t.integer "output_tokens", default: 0, null: false
    t.integer "latency_ms"
    t.integer "iterations", default: 0, null: false
    t.text "error_message"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "reserved_tokens", default: 0, null: false
    t.index ["review_run_id", "role"], name: "index_agent_steps_on_review_run_id_and_role", unique: true
    t.index ["review_run_id"], name: "index_agent_steps_on_review_run_id"
  end

  create_table "findings", force: :cascade do |t|
    t.bigint "review_run_id", null: false
    t.bigint "agent_step_id", null: false
    t.string "severity", null: false
    t.string "category", null: false
    t.string "file_path"
    t.integer "line"
    t.string "title", null: false
    t.text "body", null: false
    t.text "suggestion"
    t.boolean "kept", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["agent_step_id"], name: "index_findings_on_agent_step_id"
    t.index ["review_run_id", "kept"], name: "index_findings_on_review_run_id_and_kept"
    t.index ["review_run_id"], name: "index_findings_on_review_run_id"
  end

  create_table "review_runs", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "title", null: false
    t.text "diff", null: false
    t.string "status", default: "pending", null: false
    t.string "llm_provider", default: "fake", null: false
    t.integer "token_budget", default: 200000, null: false
    t.text "error_message"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["status"], name: "index_review_runs_on_status"
    t.index ["user_id", "created_at"], name: "index_review_runs_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_review_runs_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "paid_llm_access", default: false, null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "agent_steps", "review_runs"
  add_foreign_key "findings", "agent_steps"
  add_foreign_key "findings", "review_runs"
  add_foreign_key "review_runs", "users"
  add_foreign_key "sessions", "users"
end
