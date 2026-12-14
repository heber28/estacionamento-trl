class AddLostToTickets < ActiveRecord::Migration[8.1]
  def change
    # Ticket perdido pelo cliente: lançado à mão, com entrada e saída informadas
    add_column :tickets, :lost, :boolean, null: false, default: false
  end
end
