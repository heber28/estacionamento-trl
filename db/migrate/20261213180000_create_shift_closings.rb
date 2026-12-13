class CreateShiftClosings < ActiveRecord::Migration[8.1]
  def change
    create_table :shift_closings do |t|
      t.references :user, null: false, foreign_key: true
      t.datetime :opened_at # fim do fechamento anterior do operador (nulo no primeiro)
      t.datetime :closed_at, null: false
      t.decimal :expected_cash, precision: 10, scale: 2, null: false
      t.decimal :expected_debit, precision: 10, scale: 2, null: false
      t.decimal :expected_credit, precision: 10, scale: 2, null: false
      t.decimal :expected_pix, precision: 10, scale: 2, null: false
      t.decimal :counted_cash, precision: 10, scale: 2, null: false
      t.integer :receipts_count, null: false
      t.text :notes

      t.timestamps
    end
    add_index :shift_closings, [ :user_id, :closed_at ], unique: true
    add_index :shift_closings, :closed_at
  end
end
