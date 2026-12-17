class AddOtherReceiptsToShiftCorrections < ActiveRecord::Migration[8.1]
  def change
    # A correção passa a valer também para outros recebimentos: guarda o ticket
    # ou o recebimento (sem chave estrangeira, pois pode ter sido excluído)
    change_column_null :shift_corrections, :ticket_id, true
    add_column :shift_corrections, :other_receipt_id, :integer
    # Horário do recebimento corrigido (saída do ticket ou recebimento avulso)
    rename_column :shift_corrections, :exited_at, :received_at
  end
end
