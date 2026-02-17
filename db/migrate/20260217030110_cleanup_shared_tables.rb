# frozen_string_literal: true

class CleanupSharedTables < ActiveRecord::Migration[8.1]
  def up
    # Delete migrated asana_intake data from original tables
    # First delete plans for asana_intake requests, then requests, then memberships, then projects
    asana_intake_project_ids = execute("SELECT id FROM projects WHERE tool = 1").map { |r| r["id"] }

    if asana_intake_project_ids.any?
      ids_sql = asana_intake_project_ids.join(", ")

      # Delete plans belonging to asana_intake requests
      execute("DELETE FROM plans WHERE request_id IN (SELECT id FROM requests WHERE project_id IN (#{ids_sql}) AND source = 1)")

      # Delete asana_intake requests
      execute("DELETE FROM requests WHERE project_id IN (#{ids_sql}) AND source = 1")

      # Delete project memberships
      execute("DELETE FROM project_memberships WHERE project_id IN (#{ids_sql})")

      # Delete asana_intake projects
      execute("DELETE FROM projects WHERE id IN (#{ids_sql})")
    end

    # Remove asana-specific columns from projects
    remove_column :projects, :tool
    remove_column :projects, :asana_project_gid
    remove_column :projects, :asana_workspace_gid

    # Remove asana-intake-specific columns from requests
    remove_column :requests, :source
    remove_column :requests, :asana_task_gid
    remove_column :requests, :asana_task_url
  end

  def down
    add_column :projects, :tool, :integer, default: 0, null: false
    add_column :projects, :asana_project_gid, :string
    add_column :projects, :asana_workspace_gid, :string
    add_index :projects, :tool

    add_column :requests, :source, :integer, default: 0, null: false
    add_column :requests, :asana_task_gid, :string
    add_column :requests, :asana_task_url, :string
    add_index :requests, :source
  end
end
