class AddTenderedToPayments < ActiveRecord::Migration[8.1]
  def change
    # Valor entregue pelo cliente em dinheiro (só para cash); o troco é
    # tendered - amount. Em branco quando o operador não informou.
    add_column :payments, :tendered, :decimal, precision: 10, scale: 2
  end
end
