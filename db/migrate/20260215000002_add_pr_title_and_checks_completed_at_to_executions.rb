# frozen_string_literal: true

class AddPrTitleAndChecksCompletedAtToExecutions < ActiveRecord::Migration[8.1]
  def change
    add_column :executions, :pr_title, :string
    add_column :executions, :pr_checks_completed_at, :datetime
  end
end
