class CreateLancamentosDeCartao < ActiveRecord::Migration[8.1]
  def change
    create_table :lancamentos_de_cartao do |t|
      t.integer :forma_pagamento, null: false # débito ou crédito, como em pagamentos
      t.string :bandeira, null: false # código do extrato: MC, VS, EL…
      t.date :data_credito, null: false
      t.decimal :valor_bruto, precision: 10, scale: 2, null: false # calculado pela taxa
      t.decimal :taxa_admin, precision: 10, scale: 2, null: false # em reais, calculada
      t.decimal :valor_liquido, precision: 10, scale: 2, null: false # o que veio no extrato
      t.references :usuario, null: false, foreign_key: { to_table: :usuarios } # quem importou
      t.timestamps
    end
    add_index :lancamentos_de_cartao, :data_credito
  end
end
