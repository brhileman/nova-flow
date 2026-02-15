# frozen_string_literal: true

class AddPrDraftToExecutions < ActiveRecord::Migration[8.1]
  def change
    add_column :executions, :pr_draft, :boolean, default: false
  end
end
