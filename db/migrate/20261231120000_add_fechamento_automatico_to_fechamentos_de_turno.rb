class AddFechamentoAutomaticoToFechamentosDeTurno < ActiveRecord::Migration[8.1]
  def change
    add_column :fechamentos_de_turno, :automatico, :boolean, default: false, null: false
    # No fechamento automático ninguém contou o dinheiro
    change_column_null :fechamentos_de_turno, :dinheiro_contado, true
  end
end
