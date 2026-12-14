class CreateLendingFolderHides < ActiveRecord::Migration[8.1]
  def change
    create_table :lending_folder_hides do |t|
      t.references :coloc, null: false, foreign_key: true
      t.references :lending_folder, null: false, foreign_key: true

      t.timestamps
    end
    add_index :lending_folder_hides, [ :coloc_id, :lending_folder_id ], unique: true, name: "index_lending_folder_hides_on_coloc_and_folder"
  end
end