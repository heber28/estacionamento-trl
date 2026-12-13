class CreateMonthlyCustomers < ActiveRecord::Migration[8.1]
  def change
    create_table :monthly_customers do |t|
      t.string :name, null: false
      t.string :cpf
      t.string :phone
      t.decimal :monthly_fee, precision: 10, scale: 2, null: false
      t.integer :due_day, null: false
      t.text :notes
      t.boolean :active, default: true, null: false

      t.timestamps
    end
    add_index :monthly_customers, :cpf, unique: true
    add_index :monthly_customers, :name

    create_table :monthly_vehicles do |t|
      t.references :monthly_customer, null: false, foreign_key: true
      t.string :plate, null: false
      t.string :description

      t.timestamps
    end
    add_index :monthly_vehicles, :plate, unique: true
  end
end
