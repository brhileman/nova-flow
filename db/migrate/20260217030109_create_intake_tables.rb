# frozen_string_literal: true

class CreateIntakeTables < ActiveRecord::Migration[8.1]
  def up
    create_table :intake_projects do |t|
      t.string :name, null: false
      t.string :repo_url
      t.string :default_branch, default: "main"
      t.text :context_docs
      t.boolean :environment_configured, default: false
      t.string :asana_project_gid
      t.string :asana_workspace_gid
      t.timestamps
    end

    create_table :intake_project_memberships do |t|
      t.references :intake_project, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
      t.index [ :intake_project_id, :user_id ], unique: true
    end

    create_table :intake_requests do |t|
      t.references :intake_project, null: false, foreign_key: true
      t.text :original_input, null: false
      t.string :generated_title
      t.text :summary
      t.string :status, default: "plan_ready"
      t.string :planning_agent_id
      t.string :agent_model
      t.integer :agent_message_count_at_followup
      t.string :asana_task_gid
      t.string :asana_task_url
      t.references :created_by, foreign_key: { to_table: :users }
      t.integer :request_type, default: 0
      t.decimal :estimate_days
      t.integer :priority
      t.text :dependencies
      t.string :user_story_persona
      t.text :user_story_action
      t.text :user_story_outcome
      t.boolean :requires_design_input, default: false
      t.timestamps
    end

    add_index :intake_requests, :planning_agent_id
    add_index :intake_requests, :status

    create_table :intake_plans do |t|
      t.references :intake_request, null: false, foreign_key: true
      t.text :content
      t.references :created_by, foreign_key: { to_table: :users }
      t.integer :version, default: 1
      t.timestamps
    end

    # Migrate existing data from shared tables
    migrate_existing_data
  end

  def down
    drop_table :intake_plans
    drop_table :intake_requests
    drop_table :intake_project_memberships
    drop_table :intake_projects
  end

  private

  def migrate_existing_data
    # Find all asana_intake projects (tool=1)
    old_projects = execute("SELECT * FROM projects WHERE tool = 1")
    return if old_projects.ntuples.zero?

    old_projects.each do |proj|
      # Insert into intake_projects
      execute(<<~SQL)
        INSERT INTO intake_projects (name, repo_url, default_branch, context_docs, environment_configured, asana_project_gid, asana_workspace_gid, created_at, updated_at)
        VALUES (
          #{quote(proj["name"])},
          #{quote(proj["repo_url"])},
          #{quote(proj["default_branch"])},
          #{quote(proj["context_docs"])},
          #{proj["environment_configured"]},
          #{quote(proj["asana_project_gid"])},
          #{quote(proj["asana_workspace_gid"])},
          #{quote(proj["created_at"])},
          #{quote(proj["updated_at"])}
        )
      SQL

      new_project_id = execute("SELECT currval(pg_get_serial_sequence('intake_projects', 'id'))").first["currval"]
      old_project_id = proj["id"]

      # Copy memberships
      execute(<<~SQL)
        INSERT INTO intake_project_memberships (intake_project_id, user_id, created_at, updated_at)
        SELECT #{new_project_id}, user_id, created_at, updated_at
        FROM project_memberships
        WHERE project_id = #{old_project_id}
      SQL

      # Copy requests (source=1 means asana_intake)
      old_requests = execute("SELECT * FROM requests WHERE project_id = #{old_project_id} AND source = 1")
      old_requests.each do |req|
        execute(<<~SQL)
          INSERT INTO intake_requests (
            intake_project_id, original_input, generated_title, summary, status,
            planning_agent_id, agent_model, agent_message_count_at_followup,
            asana_task_gid, asana_task_url, created_by_id, request_type,
            estimate_days, priority, dependencies, user_story_persona,
            user_story_action, user_story_outcome, requires_design_input,
            created_at, updated_at
          ) VALUES (
            #{new_project_id},
            #{quote(req["original_input"])},
            #{quote(req["generated_title"])},
            #{quote(req["summary"])},
            #{quote(req["status"])},
            #{quote(req["planning_agent_id"])},
            #{quote(req["agent_model"])},
            #{req["agent_message_count_at_followup"] || "NULL"},
            #{quote(req["asana_task_gid"])},
            #{quote(req["asana_task_url"])},
            #{req["created_by_id"] || "NULL"},
            #{req["request_type"] || 0},
            #{req["estimate_days"] || "NULL"},
            #{req["priority"] || "NULL"},
            #{quote(req["dependencies"])},
            #{quote(req["user_story_persona"])},
            #{quote(req["user_story_action"])},
            #{quote(req["user_story_outcome"])},
            #{req["requires_design_input"] || false},
            #{quote(req["created_at"])},
            #{quote(req["updated_at"])}
          )
        SQL

        new_request_id = execute("SELECT currval(pg_get_serial_sequence('intake_requests', 'id'))").first["currval"]
        old_request_id = req["id"]

        # Copy plans
        execute(<<~SQL)
          INSERT INTO intake_plans (intake_request_id, content, created_by_id, version, created_at, updated_at)
          SELECT #{new_request_id}, content, created_by_id, version, created_at, updated_at
          FROM plans
          WHERE request_id = #{old_request_id}
        SQL
      end
    end
  end

  def quote(value)
    return "NULL" if value.nil?
    ActiveRecord::Base.connection.quote(value)
  end
end
