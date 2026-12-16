class CreateTasks < ActiveRecord::Migration[8.1]
  def change
    create_table :tasks do |t|
      t.references :coloc, null: false, foreign_key: true
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :title, null: false
      t.text :notes
      t.datetime :due_at, null: false
      t.string :recurrence, null: false, default: "none"
      t.integer :weekdays, null: false, default: 0
      t.date :until_on

      t.timestamps
    end

    create_table :task_completions do |t|
      t.references :task, null: false, foreign_key: true
      t.references :user, foreign_key: { on_delete: :nullify }
      t.date :occurrence_on, null: false
      t.datetime :completed_at, null: false

      t.timestamps
    end
    add_index :task_completions, [ :task_id, :occurrence_on ], unique: true

    create_table :task_mutes do |t|
      t.references :task, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true

      t.timestamps
    end
    add_index :task_mutes, [ :task_id, :user_id ], unique: true
  end
end
