class AddAsanaFieldsToProjectsAndRequests < ActiveRecord::Migration[8.1]
  def change
    # Asana integration fields on projects
    add_column :projects, :asana_project_gid, :string
    add_column :projects, :asana_workspace_gid, :string

    # Asana integration fields on requests
    add_column :requests, :asana_task_gid, :string
    add_column :requests, :asana_task_url, :string
    add_column :requests, :source, :integer, default: 0, null: false

    add_index :requests, :source
  end
end
