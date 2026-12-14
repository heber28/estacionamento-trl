class DropProductsAndSales < ActiveRecord::Migration[8.1]
  def up
    drop_table :sale_items
    drop_table :sales
    drop_table :products
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
