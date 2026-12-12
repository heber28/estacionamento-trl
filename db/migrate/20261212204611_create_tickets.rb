class CreateTickets < ActiveRecord::Migration[8.1]
  def change
    create_table :tickets do |t|
      t.references :price_table, null: false, foreign_key: true
      t.datetime :entered_at, null: false
      t.datetime :exited_at
      t.decimal :amount, precision: 10, scale: 2
      t.integer :payment_method

      t.timestamps
    end

    add_index :tickets, :entered_at
    add_index :tickets, :exited_at
  end
end
