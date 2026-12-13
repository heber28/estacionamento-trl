class AddAgreementToTickets < ActiveRecord::Migration[8.1]
  def change
    add_reference :tickets, :agreement, foreign_key: true
    # Cópia do tempo abonado no momento da saída: alterar o convênio depois
    # não muda o histórico.
    add_column :tickets, :agreement_free_minutes, :integer
  end
end
