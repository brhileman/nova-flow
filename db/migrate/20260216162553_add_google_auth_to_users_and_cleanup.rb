# frozen_string_literal: true

class AddGoogleAuthToUsersAndCleanup < ActiveRecord::Migration[8.1]
  def change
    # Add Google OAuth fields to users
    add_column :users, :google_uid, :string
    add_column :users, :avatar_url, :string
    add_column :users, :admin, :boolean, default: false, null: false

    add_index :users, :google_uid, unique: true

    # Remove role column from users (pm/designer/dev distinction is going away)
    remove_index :users, :role, if_exists: true
    remove_column :users, :role, :integer, default: 0, null: false

    # Remove role-based project assignments (replaced by project_memberships later)
    remove_foreign_key :projects, :users, column: :pm_id, if_exists: true
    remove_foreign_key :projects, :users, column: :designer_id, if_exists: true
    remove_foreign_key :projects, :users, column: :dev_id, if_exists: true
    remove_index :projects, :pm_id, if_exists: true
    remove_index :projects, :designer_id, if_exists: true
    remove_index :projects, :dev_id, if_exists: true
    remove_column :projects, :pm_id, :bigint
    remove_column :projects, :designer_id, :bigint
    remove_column :projects, :dev_id, :bigint

    # Drop the approvals table entirely
    drop_table :approvals do |t|
      t.bigint :request_id, null: false
      t.bigint :user_id, null: false
      t.string :phase, null: false
      t.timestamps
    end
  end
end
