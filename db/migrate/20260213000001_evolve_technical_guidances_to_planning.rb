# frozen_string_literal: true

class EvolveTechnicalGuidancesToPlanning < ActiveRecord::Migration[8.1]
  def change
    change_table :technical_guidances do |t|
      t.text :plan_content        # AI-generated technical plan markdown
      t.string :status, default: "empty", null: false  # empty, generating, needs_clarification, ready
      t.string :agent_id          # Cursor API agent ID
      t.text :original_prompt     # User's initial planning prompt
      t.remove :notes, type: :text # No existing data to preserve
    end

    add_index :technical_guidances, :status
    add_index :technical_guidances, :agent_id
  end
end
