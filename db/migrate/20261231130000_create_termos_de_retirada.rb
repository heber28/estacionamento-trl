class CreateTermosDeRetirada < ActiveRecord::Migration[8.1]
  def change
    create_table :termos_de_retirada do |t|
      t.references :mensalista, foreign_key: { to_table: :mensalistas }
      t.string :placa, null: false
      t.integer :ano, null: false
      t.string :codigo_renavam, null: false
      t.string :nome, null: false
      t.string :endereco, null: false
      t.string :cidade, null: false
      t.string :uf, null: false, limit: 2
      t.string :cpf, null: false
      t.string :telefone, null: false
      t.string :condutor, null: false
      t.string :documento, null: false
      t.integer :diarias, null: false
      t.references :usuario, null: false, foreign_key: { to_table: :usuarios } # quem cadastrou
      t.timestamps
    end
    add_index :termos_de_retirada, :placa
  end
end
