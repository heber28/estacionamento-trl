class AddDiscountToTickets < ActiveRecord::Migration[8.1]
  def change
    # amount passa a ser o valor recebido; amount_due é o calculado pela tabela
    add_column :tickets, :amount_due, :decimal, precision: 10, scale: 2
    add_column :tickets, :discount_reason, :string

    reversible do |dir|
      dir.up { execute "UPDATE tickets SET amount_due = amount WHERE amount IS NOT NULL" }
    end
  end
end
