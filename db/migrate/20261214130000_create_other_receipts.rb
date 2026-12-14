class CreateOtherReceipts < ActiveRecord::Migration[8.1]
  def change
    create_table :other_receipts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :description, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.datetime :received_at, null: false

      t.timestamps
    end
    add_index :other_receipts, :received_at
  end
end
