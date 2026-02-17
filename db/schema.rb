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

ActiveRecord::Schema[8.1].define(version: 2026_02_17_063927) do
  create_schema "extensions"

  # These are extensions that must be enabled in order to support this database
  enable_extension "extensions.pg_stat_statements"
  enable_extension "extensions.pgcrypto"
  enable_extension "extensions.uuid-ossp"
  enable_extension "graphql.pg_graphql"
  enable_extension "pg_catalog.plpgsql"
  enable_extension "vault.supabase_vault"

  create_table "public.active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "public.active_storage_blobs", force: :cascade do |t|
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

  create_table "public.active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "public.comments", force: :cascade do |t|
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

  create_table "public.decomposition_plans", force: :cascade do |t|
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

  create_table "public.design_guidances", force: :cascade do |t|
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

  create_table "public.executions", force: :cascade do |t|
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

  create_table "public.figma_links", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.bigint "design_guidance_id", null: false
    t.integer "position", default: 0
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.index ["design_guidance_id", "position"], name: "index_figma_links_on_design_guidance_id_and_position"
    t.index ["design_guidance_id"], name: "index_figma_links_on_design_guidance_id"
  end

  create_table "public.intake_plans", force: :cascade do |t|
    t.text "content"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.bigint "intake_request_id", null: false
    t.datetime "updated_at", null: false
    t.integer "version", default: 1
    t.index ["created_by_id"], name: "index_intake_plans_on_created_by_id"
    t.index ["intake_request_id"], name: "index_intake_plans_on_intake_request_id"
  end

  create_table "public.intake_project_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "intake_project_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["intake_project_id", "user_id"], name: "idx_on_intake_project_id_user_id_ec0017d764", unique: true
    t.index ["intake_project_id"], name: "index_intake_project_memberships_on_intake_project_id"
    t.index ["user_id"], name: "index_intake_project_memberships_on_user_id"
  end

  create_table "public.intake_projects", force: :cascade do |t|
    t.string "asana_project_gid"
    t.string "asana_workspace_gid"
    t.text "context_docs"
    t.datetime "created_at", null: false
    t.string "default_branch", default: "main"
    t.boolean "environment_configured", default: false
    t.string "name", null: false
    t.string "repo_url"
    t.datetime "updated_at", null: false
  end

  create_table "public.intake_requests", force: :cascade do |t|
    t.integer "agent_message_count_at_followup"
    t.string "agent_model"
    t.string "asana_task_gid"
    t.string "asana_task_url"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.text "dependencies"
    t.decimal "estimate_days"
    t.string "generated_title"
    t.bigint "intake_project_id", null: false
    t.text "original_input", null: false
    t.string "planning_agent_id"
    t.integer "priority"
    t.integer "request_type", default: 0
    t.boolean "requires_design_input", default: false
    t.string "status", default: "plan_ready"
    t.text "summary"
    t.datetime "updated_at", null: false
    t.text "user_story_action"
    t.text "user_story_outcome"
    t.string "user_story_persona"
    t.index ["created_by_id"], name: "index_intake_requests_on_created_by_id"
    t.index ["intake_project_id"], name: "index_intake_requests_on_intake_project_id"
    t.index ["planning_agent_id"], name: "index_intake_requests_on_planning_agent_id"
    t.index ["status"], name: "index_intake_requests_on_status"
  end

  create_table "public.plans", force: :cascade do |t|
    t.text "content"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.bigint "request_id", null: false
    t.datetime "updated_at", null: false
    t.integer "version", default: 1
    t.index ["created_by_id"], name: "index_plans_on_created_by_id"
    t.index ["request_id"], name: "index_plans_on_request_id"
  end

  create_table "public.project_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "project_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["project_id", "user_id"], name: "index_project_memberships_on_project_id_and_user_id", unique: true
    t.index ["project_id"], name: "index_project_memberships_on_project_id"
    t.index ["user_id"], name: "index_project_memberships_on_user_id"
  end

  create_table "public.projects", force: :cascade do |t|
    t.text "context_docs"
    t.datetime "created_at", null: false
    t.string "default_branch", default: "main"
    t.boolean "environment_configured", default: false
    t.string "name", null: false
    t.string "repo_url", null: false
    t.datetime "updated_at", null: false
  end

  create_table "public.request_groups", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.bigint "decomposition_plan_id"
    t.text "description"
    t.string "name", null: false
    t.integer "position"
    t.bigint "project_id", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_request_groups_on_created_by_id"
    t.index ["decomposition_plan_id"], name: "index_request_groups_on_decomposition_plan_id"
    t.index ["project_id", "name"], name: "index_request_groups_on_project_id_and_name", unique: true
    t.index ["project_id", "position"], name: "index_request_groups_on_project_id_and_position"
    t.index ["project_id"], name: "index_request_groups_on_project_id"
  end

  create_table "public.requests", force: :cascade do |t|
    t.integer "agent_message_count_at_followup"
    t.string "agent_model"
    t.bigint "assignee_id"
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
    t.index ["assignee_id"], name: "index_requests_on_assignee_id"
    t.index ["created_by_id"], name: "index_requests_on_created_by_id"
    t.index ["project_id", "position"], name: "index_requests_on_project_id_and_position"
    t.index ["project_id", "request_number"], name: "index_requests_on_project_id_and_request_number", unique: true
    t.index ["project_id"], name: "index_requests_on_project_id"
    t.index ["request_group_id"], name: "index_requests_on_request_group_id"
    t.index ["request_type"], name: "index_requests_on_request_type"
    t.index ["status"], name: "index_requests_on_status"
  end

  create_table "public.solid_queue_blocked_executions", force: :cascade do |t|
    t.string "concurrency_key", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "public.solid_queue_claimed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "public.solid_queue_failed_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "error"
    t.bigint "job_id", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "public.solid_queue_jobs", force: :cascade do |t|
    t.string "active_job_id"
    t.text "arguments"
    t.string "class_name", null: false
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "finished_at"
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at"
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "public.solid_queue_pauses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "queue_name", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "public.solid_queue_processes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "hostname"
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.text "metadata"
    t.string "name", null: false
    t.integer "pid", null: false
    t.bigint "supervisor_id"
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "public.solid_queue_ready_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "public.solid_queue_recurring_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.datetime "run_at", null: false
    t.string "task_key", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "public.solid_queue_recurring_tasks", force: :cascade do |t|
    t.text "arguments"
    t.string "class_name"
    t.string "command", limit: 2048
    t.datetime "created_at", null: false
    t.text "description"
    t.string "key", null: false
    t.integer "priority", default: 0
    t.string "queue_name"
    t.string "schedule", null: false
    t.boolean "static", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "public.solid_queue_scheduled_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "job_id", null: false
    t.integer "priority", default: 0, null: false
    t.string "queue_name", null: false
    t.datetime "scheduled_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "public.solid_queue_semaphores", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.integer "value", default: 1, null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "public.technical_guidances", force: :cascade do |t|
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

  create_table "public.users", force: :cascade do |t|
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

  add_foreign_key "public.active_storage_attachments", "public.active_storage_blobs", column: "blob_id"
  add_foreign_key "public.active_storage_variant_records", "public.active_storage_blobs", column: "blob_id"
  add_foreign_key "public.comments", "public.requests"
  add_foreign_key "public.comments", "public.users"
  add_foreign_key "public.decomposition_plans", "public.projects"
  add_foreign_key "public.decomposition_plans", "public.users", column: "created_by_id"
  add_foreign_key "public.design_guidances", "public.requests"
  add_foreign_key "public.design_guidances", "public.users"
  add_foreign_key "public.executions", "public.requests"
  add_foreign_key "public.figma_links", "public.design_guidances"
  add_foreign_key "public.intake_plans", "public.intake_requests"
  add_foreign_key "public.intake_plans", "public.users", column: "created_by_id"
  add_foreign_key "public.intake_project_memberships", "public.intake_projects"
  add_foreign_key "public.intake_project_memberships", "public.users"
  add_foreign_key "public.intake_requests", "public.intake_projects"
  add_foreign_key "public.intake_requests", "public.users", column: "created_by_id"
  add_foreign_key "public.plans", "public.requests"
  add_foreign_key "public.plans", "public.users", column: "created_by_id"
  add_foreign_key "public.project_memberships", "public.projects"
  add_foreign_key "public.project_memberships", "public.users"
  add_foreign_key "public.request_groups", "public.decomposition_plans"
  add_foreign_key "public.request_groups", "public.projects"
  add_foreign_key "public.request_groups", "public.users", column: "created_by_id"
  add_foreign_key "public.requests", "public.projects"
  add_foreign_key "public.requests", "public.request_groups"
  add_foreign_key "public.requests", "public.users", column: "assignee_id"
  add_foreign_key "public.requests", "public.users", column: "created_by_id"
  add_foreign_key "public.solid_queue_blocked_executions", "public.solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "public.solid_queue_claimed_executions", "public.solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "public.solid_queue_failed_executions", "public.solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "public.solid_queue_ready_executions", "public.solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "public.solid_queue_recurring_executions", "public.solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "public.solid_queue_scheduled_executions", "public.solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "public.technical_guidances", "public.requests"
  add_foreign_key "public.technical_guidances", "public.users"

end
