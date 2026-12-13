class CreateMonthlyPayments < ActiveRecord::Migration[8.1]
  def change
    create_table :monthly_payments do |t|
      t.references :monthly_customer, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.date :reference_month, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.integer :payment_method, null: false
      t.datetime :paid_at, null: false

      t.timestamps
    end
    add_index :monthly_payments, [ :monthly_customer_id, :reference_month ], unique: true
    add_index :monthly_payments, :paid_at
  end
end
