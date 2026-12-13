class CreatePayments < ActiveRecord::Migration[8.1]
  def change
    # Um ticket pode ser pago em mais de uma forma (ex.: parte em dinheiro,
    # parte no Pix). Cada forma usada vira uma linha; tickets.amount continua
    # sendo o total recebido.
    create_table :payments do |t|
      t.references :ticket, null: false, foreign_key: true, index: false
      t.integer :payment_method, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.timestamps
    end
    add_index :payments, [ :ticket_id, :payment_method ], unique: true
  end
end
