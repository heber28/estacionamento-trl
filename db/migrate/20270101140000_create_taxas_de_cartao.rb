class CreateTaxasDeCartao < ActiveRecord::Migration[8.1]
  class Taxa < ActiveRecord::Base
    self.table_name = "taxas_de_cartao"
  end

  def change
    create_table :taxas_de_cartao do |t|
      t.integer :forma_pagamento, null: false, index: { unique: true }
      t.decimal :percentual, precision: 6, scale: 4, null: false
      t.integer :dias_para_credito, null: false # dias corridos
      t.timestamps
    end

    # Taxas contratadas em janeiro de 2027: débito (1) e crédito (2)
    up_only do
      Taxa.reset_column_information
      Taxa.create!(forma_pagamento: 1, percentual: "1.6054", dias_para_credito: 1)
      Taxa.create!(forma_pagamento: 2, percentual: "2.7142", dias_para_credito: 30)
    end

    # Gravados na saída; nulos nas outras formas e em cartão sem taxa cadastrada
    add_column :pagamentos, :data_credito, :date
    add_column :pagamentos, :valor_taxa_cartao, :decimal, precision: 10, scale: 2
    add_column :pagamentos, :valor_liquido, :decimal, precision: 10, scale: 2
  end
end
