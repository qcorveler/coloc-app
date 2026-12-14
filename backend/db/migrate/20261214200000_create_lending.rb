class CreateLending < ActiveRecord::Migration[8.1]
  def change
    create_table :lending_folders do |t|
      t.references :coloc, foreign_key: true
      t.references :parent, foreign_key: { to_table: :lending_folders }
      t.references :created_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :name, null: false
      t.string :name_key, null: false
      t.integer :coloc_key, null: false, default: 0
      t.integer :parent_key, null: false, default: 0
      t.integer :position, null: false

      t.timestamps
    end
    add_index :lending_folders, [ :coloc_key, :parent_key, :name_key ], unique: true, name: "index_lending_folders_on_sibling_name"

    create_table :lending_items do |t|
      t.references :coloc, null: false, foreign_key: true
      t.references :owner, null: false, foreign_key: { to_table: :users }
      t.references :lending_folder, null: false, foreign_key: true
      t.string :name, null: false
      t.text :description, null: false

      t.timestamps
    end

    create_table :borrow_requests do |t|
      t.references :lending_item, null: false, foreign_key: true
      t.references :requester, null: false, foreign_key: { to_table: :users }
      t.string :status, null: false, default: "pending"
      t.text :message

      t.timestamps
    end
    add_index :borrow_requests, [ :lending_item_id, :requester_id ], unique: true, where: "status = 'pending'", name: "index_borrow_requests_pending_once"
    add_index :borrow_requests, :lending_item_id, unique: true, where: "status = 'accepted'", name: "index_borrow_requests_accepted_once"

    reversible do |dir|
      dir.up { seed_catalog }
    end
  end

  def seed_catalog
    LendingFolder.reset_column_information
    LendingFolder.ensure_catalog!
  end
end
