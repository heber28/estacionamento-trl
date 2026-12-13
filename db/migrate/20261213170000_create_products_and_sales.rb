class CreateProductsAndSales < ActiveRecord::Migration[8.1]
  def change
    create_table :products do |t|
      t.string :name, null: false
      t.decimal :price, precision: 10, scale: 2, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end
    add_index :products, :name, unique: true

    create_table :sales do |t|
      t.references :user, null: false, foreign_key: true
      t.datetime :sold_at, null: false
      t.decimal :total, precision: 10, scale: 2, null: false
      t.integer :payment_method, null: false
      t.decimal :tendered, precision: 10, scale: 2

      t.timestamps
    end
    add_index :sales, :sold_at

    create_table :sale_items do |t|
      t.references :sale, null: false, foreign_key: true
      t.references :product, null: false, foreign_key: true
      t.integer :quantity, null: false
      t.decimal :unit_price, precision: 10, scale: 2, null: false

      t.timestamps
    end
  end
end
