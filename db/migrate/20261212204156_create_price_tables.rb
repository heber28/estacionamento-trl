class CreatePriceTables < ActiveRecord::Migration[8.1]
  def change
    create_table :price_tables do |t|
      t.string :name, null: false
      t.integer :tolerance_minutes, null: false, default: 0
      t.integer :first_period_minutes, null: false, default: 60
      t.decimal :first_period_price, precision: 10, scale: 2, null: false, default: 0
      t.integer :additional_period_minutes, null: false, default: 60
      t.decimal :additional_period_price, precision: 10, scale: 2, null: false, default: 0
      t.decimal :daily_price, precision: 10, scale: 2
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    # Só pode existir uma tabela ativa
    add_index :price_tables, :active, unique: true, where: "active = 1",
      name: "index_price_tables_on_single_active"
  end
end
