# frozen_string_literal: true

class AddPrStatusFieldsToExecutions < ActiveRecord::Migration[8.1]
  def change
    add_column :executions, :pr_state, :string              # "open", "closed", "merged"
    add_column :executions, :pr_review_status, :string       # "pending", "approved", "changes_requested"
    add_column :executions, :pr_merged_at, :datetime
    add_column :executions, :pr_checks_status, :string       # "pending", "success", "failure"
    add_column :executions, :pr_checks_summary, :text        # Condensed failure details for display + agent context
    add_column :executions, :pr_commit_count, :integer, default: 0
    add_column :executions, :pr_last_pushed_at, :datetime
    add_column :executions, :pr_last_reviewed_at, :datetime
    add_column :executions, :pr_head_branch, :string         # For matching push events to PRs
    add_column :executions, :pr_head_sha, :string            # For matching check suite events
    add_column :executions, :pr_status_synced_at, :datetime
  end
end
