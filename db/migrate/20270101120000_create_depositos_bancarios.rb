class CreateDepositosBancarios < ActiveRecord::Migration[8.1]
  def change
    create_table :depositos_bancarios do |t|
      t.decimal :valor, precision: 10, scale: 2, null: false
      t.date :depositado_em, null: false
      t.text :observacoes
      t.references :usuario, null: false, foreign_key: { to_table: :usuarios } # quem registrou
      t.timestamps
    end
    add_index :depositos_bancarios, :depositado_em

    # Depósito em que entrou o dinheiro do turno (nulo: ainda a depositar)
    add_reference :fechamentos_de_turno, :deposito_bancario, foreign_key: { to_table: :depositos_bancarios }
  end
end
