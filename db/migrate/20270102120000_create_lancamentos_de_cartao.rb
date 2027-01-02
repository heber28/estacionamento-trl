class CreateLancamentosDeCartao < ActiveRecord::Migration[8.1]
  def change
    create_table :lancamentos_de_cartao do |t|
      t.integer :forma_pagamento, null: false # débito ou crédito, como em pagamentos
      t.date :data_credito, null: false
      t.decimal :valor_bruto, precision: 10, scale: 2, null: false
      t.decimal :taxa_admin, precision: 10, scale: 2, null: false # em reais
      t.decimal :valor_liquido, precision: 10, scale: 2, null: false
      t.references :usuario, null: false, foreign_key: { to_table: :usuarios } # quem cadastrou
      t.timestamps
    end
    add_index :lancamentos_de_cartao, :data_credito
  end
end
