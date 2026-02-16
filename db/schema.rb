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

ActiveRecord::Schema[8.1].define(version: 2026_02_16_163615) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "comments", force: :cascade do |t|
    t.string "author_name"
    t.string "author_type"
    t.string "comment_type", default: "agent_chat", null: false
    t.text "content"
    t.datetime "created_at", null: false
    t.string "phase"
    t.bigint "request_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["comment_type"], name: "index_comments_on_comment_type"
    t.index ["request_id"], name: "index_comments_on_request_id"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "decomposition_plans", force: :cascade do |t|
    t.string "agent_id"
    t.integer "agent_message_count_at_followup"
    t.string "agent_model"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.text "original_input", null: false
    t.text "plan_content"
    t.bigint "project_id", null: false
    t.string "status", default: "planning"
    t.string "title"
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_decomposition_plans_on_agent_id"
    t.index ["created_by_id"], name: "index_decomposition_plans_on_created_by_id"
    t.index ["project_id"], name: "index_decomposition_plans_on_project_id"
    t.index ["status"], name: "index_decomposition_plans_on_status"
  end

  create_table "design_guidances", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "provided_at"
    t.string "provided_by"
    t.bigint "request_id", null: false
    t.text "specifications"
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["request_id"], name: "index_design_guidances_on_request_id"
    t.index ["user_id"], name: "index_design_guidances_on_user_id"
  end

  create_table "executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "pr_checks_completed_at"
    t.string "pr_checks_status"
    t.text "pr_checks_summary"
    t.integer "pr_commit_count", default: 0
    t.boolean "pr_draft", default: false
    t.string "pr_head_branch"
    t.string "pr_head_sha"
    t.datetime "pr_last_pushed_at"
    t.datetime "pr_last_reviewed_at"
    t.datetime "pr_merged_at"
    t.string "pr_review_status"
    t.string "pr_state"
    t.datetime "pr_status_synced_at"
    t.string "pr_title"
    t.string "pr_url"
    t.string "preview_url"
    t.bigint "request_id", null: false
    t.text "summary"
    t.datetime "updated_at", null: false
    t.index ["request_id"], name: "index_executions_on_request_id"
  end

  create_table "figma_links", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.bigint "design_guidance_id", null: false
    t.integer "position", default: 0
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.index ["design_guidance_id", "position"], name: "index_figma_links_on_design_guidance_id_and_position"
    t.index ["design_guidance_id"], name: "index_figma_links_on_design_guidance_id"
  end

  create_table "plans", force: :cascade do |t|
    t.text "content"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.bigint "request_id", null: false
    t.datetime "updated_at", null: false
    t.integer "version", default: 1
    t.index ["created_by_id"], name: "index_plans_on_created_by_id"
    t.index ["request_id"], name: "index_plans_on_request_id"
  end

  create_table "project_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "project_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["project_id", "user_id"], name: "index_project_memberships_on_project_id_and_user_id", unique: true
    t.index ["project_id"], name: "index_project_memberships_on_project_id"
    t.index ["user_id"], name: "index_project_memberships_on_user_id"
  end

  create_table "projects", force: :cascade do |t|
    t.text "context_docs"
    t.datetime "created_at", null: false
    t.string "default_branch", default: "main"
    t.boolean "environment_configured", default: false
    t.string "name", null: false
    t.string "repo_url", null: false
    t.datetime "updated_at", null: false
  end

  create_table "request_groups", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.bigint "decomposition_plan_id"
    t.text "description"
    t.string "name", null: false
    t.bigint "project_id", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_request_groups_on_created_by_id"
    t.index ["decomposition_plan_id"], name: "index_request_groups_on_decomposition_plan_id"
    t.index ["project_id", "name"], name: "index_request_groups_on_project_id_and_name", unique: true
    t.index ["project_id"], name: "index_request_groups_on_project_id"
  end

  create_table "requests", force: :cascade do |t|
    t.integer "agent_message_count_at_followup"
    t.string "agent_model"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.text "dependencies"
    t.decimal "estimate_days"
    t.string "execution_agent_id"
    t.string "execution_agent_model"
    t.string "generated_title"
    t.text "original_input", null: false
    t.string "planning_agent_id"
    t.integer "position"
    t.integer "priority"
    t.bigint "project_id", null: false
    t.bigint "request_group_id"
    t.integer "request_number"
    t.integer "request_type", default: 0
    t.boolean "requires_design_input", default: false
    t.string "status", default: "plan_ready"
    t.text "summary"
    t.datetime "updated_at", null: false
    t.text "user_story_action"
    t.text "user_story_outcome"
    t.string "user_story_persona"
    t.index ["created_by_id"], name: "index_requests_on_created_by_id"
    t.index ["project_id", "position"], name: "index_requests_on_project_id_and_position"
    t.index ["project_id", "request_number"], name: "index_requests_on_project_id_and_request_number", unique: true
    t.index ["project_id"], name: "index_requests_on_project_id"
    t.index ["request_group_id"], name: "index_requests_on_request_group_id"
    t.index ["request_type"], name: "index_requests_on_request_type"
    t.index ["status"], name: "index_requests_on_status"
  end

  create_table "technical_guidances", force: :cascade do |t|
    t.string "agent_id"
    t.integer "agent_message_count_at_followup"
    t.string "agent_model"
    t.datetime "created_at", null: false
    t.text "original_prompt"
    t.text "plan_content"
    t.bigint "request_id", null: false
    t.string "status", default: "empty", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["agent_id"], name: "index_technical_guidances_on_agent_id"
    t.index ["request_id"], name: "index_technical_guidances_on_request_id", unique: true
    t.index ["status"], name: "index_technical_guidances_on_status"
    t.index ["user_id"], name: "index_technical_guidances_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.boolean "admin", default: false, null: false
    t.string "avatar_url"
    t.datetime "created_at", null: false
    t.string "email"
    t.string "google_uid"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["google_uid"], name: "index_users_on_google_uid", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "comments", "requests"
  add_foreign_key "comments", "users"
  add_foreign_key "decomposition_plans", "projects"
  add_foreign_key "decomposition_plans", "users", column: "created_by_id"
  add_foreign_key "design_guidances", "requests"
  add_foreign_key "design_guidances", "users"
  add_foreign_key "executions", "requests"
  add_foreign_key "figma_links", "design_guidances"
  add_foreign_key "plans", "requests"
  add_foreign_key "plans", "users", column: "created_by_id"
  add_foreign_key "project_memberships", "projects"
  add_foreign_key "project_memberships", "users"
  add_foreign_key "request_groups", "decomposition_plans"
  add_foreign_key "request_groups", "projects"
  add_foreign_key "request_groups", "users", column: "created_by_id"
  add_foreign_key "requests", "projects"
  add_foreign_key "requests", "request_groups"
  add_foreign_key "requests", "users", column: "created_by_id"
  add_foreign_key "technical_guidances", "requests"
  add_foreign_key "technical_guidances", "users"
end
