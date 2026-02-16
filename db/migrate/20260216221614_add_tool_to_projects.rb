class AddToolToProjects < ActiveRecord::Migration[8.1]
  def change
    add_column :projects, :tool, :integer, default: 0, null: false
    add_index :projects, :tool
  end
end
