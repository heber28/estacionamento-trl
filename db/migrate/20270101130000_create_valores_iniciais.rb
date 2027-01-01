class CreateValoresIniciais < ActiveRecord::Migration[8.1]
  def change
    create_table :valores_iniciais do |t|
      t.decimal :valor, precision: 10, scale: 2, null: false
      t.date :data, null: false
      t.string :descricao
      t.references :usuario, null: false, foreign_key: { to_table: :usuarios } # quem cadastrou
      # Depósito em que o valor entrou (nulo: ainda a depositar)
      t.references :deposito_bancario, foreign_key: { to_table: :depositos_bancarios }
      t.timestamps
    end
  end
end
