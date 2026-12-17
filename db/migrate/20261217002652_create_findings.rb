class CreateFindings < ActiveRecord::Migration[8.1]
  def change
    create_table :findings do |t|
      t.references :review_run, null: false, foreign_key: true
      t.references :agent_step, null: false, foreign_key: true
      t.string :severity, null: false
      t.string :category, null: false
      t.string :file_path
      t.integer :line
      t.string :title, null: false
      t.text :body, null: false
      t.text :suggestion
      t.boolean :kept, null: false, default: false

      t.timestamps
    end
    add_index :findings, [ :review_run_id, :kept ]
  end
end
