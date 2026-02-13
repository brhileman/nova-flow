# frozen_string_literal: true

class AddMessageCountToTechnicalGuidances < ActiveRecord::Migration[8.1]
  def change
    add_column :technical_guidances, :agent_message_count_at_followup, :integer
  end
end
