# frozen_string_literal: true

class AddAgentModelColumns < ActiveRecord::Migration[8.0]
  def change
    # Model used by the planning/intake agent
    add_column :requests, :agent_model, :string
    # Model used by the execution (build) agent -- may differ from planning model
    add_column :requests, :execution_agent_model, :string

    add_column :technical_guidances, :agent_model, :string
    add_column :decomposition_plans, :agent_model, :string
  end
end
