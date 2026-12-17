class CreateReviewRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :review_runs do |t|
      t.references :user, null: false, foreign_key: true
      t.string :title, null: false
      t.text :diff, null: false
      t.string :status, null: false, default: "pending"
      t.string :llm_provider, null: false, default: "fake"
      t.integer :token_budget, null: false, default: 200_000
      t.text :error_message
      t.datetime :started_at
      t.datetime :finished_at

      t.timestamps
    end
    add_index :review_runs, [ :user_id, :created_at ]
    add_index :review_runs, :status
  end
end
