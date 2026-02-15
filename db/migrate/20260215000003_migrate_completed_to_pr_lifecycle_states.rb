# frozen_string_literal: true

class MigrateCompletedToPrLifecycleStates < ActiveRecord::Migration[8.1]
  def up
    # Convert existing "completed" requests to the appropriate new state
    # based on their execution's PR status
    execute <<~SQL
      UPDATE requests
      SET status = CASE
        WHEN id IN (
          SELECT r.id FROM requests r
          JOIN executions e ON e.request_id = r.id
          WHERE r.status = 'completed' AND e.pr_state = 'merged'
        ) THEN 'merged'
        WHEN id IN (
          SELECT r.id FROM requests r
          JOIN executions e ON e.request_id = r.id
          WHERE r.status = 'completed' AND e.pr_state = 'closed'
        ) THEN 'closed'
        WHEN id IN (
          SELECT r.id FROM requests r
          JOIN executions e ON e.request_id = r.id
          WHERE r.status = 'completed' AND e.pr_review_status = 'changes_requested'
        ) THEN 'changes_requested'
        ELSE 'in_review'
      END
      WHERE status = 'completed'
    SQL
  end

  def down
    execute <<~SQL
      UPDATE requests
      SET status = 'completed'
      WHERE status IN ('in_review', 'changes_requested', 'merged', 'closed')
    SQL
  end
end
