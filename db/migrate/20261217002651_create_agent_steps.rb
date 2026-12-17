class CreateAgentSteps < ActiveRecord::Migration[8.1]
  def change
    create_table :agent_steps do |t|
      t.references :review_run, null: false, foreign_key: true
      t.string :role, null: false
      t.string :status, null: false, default: "queued"
      t.jsonb :output, null: false, default: {}
      t.integer :input_tokens, null: false, default: 0
      t.integer :output_tokens, null: false, default: 0
      t.integer :latency_ms
      t.integer :iterations, null: false, default: 0
      t.text :error_message
      t.datetime :started_at
      t.datetime :finished_at

      t.timestamps
    end
    add_index :agent_steps, [ :review_run_id, :role ], unique: true
  end
end
