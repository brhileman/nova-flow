class AddPositionToRequestGroups < ActiveRecord::Migration[8.1]
  def change
    add_column :request_groups, :position, :integer
    add_index :request_groups, [ :project_id, :position ]
  end
end
