class AddReservedTokensToAgentSteps < ActiveRecord::Migration[8.1]
  def change
    add_column :agent_steps, :reserved_tokens, :integer, default: 0, null: false
  end
end
