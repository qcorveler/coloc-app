class AllowNullOwnerOnLendingItems < ActiveRecord::Migration[8.1]
  def change
    change_column_null :lending_items, :owner_id, true
  end
end
