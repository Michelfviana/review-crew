class AddPaidLlmAccessToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :paid_llm_access, :boolean, default: false, null: false
  end
end
