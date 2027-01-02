class AddIsentoEIdAntigoToMensalistas < ActiveRecord::Migration[8.1]
  def change
    add_column :mensalistas, :isento, :boolean, default: false, null: false
    add_column :mensalistas, :id_sistema_antigo, :integer
    add_index :mensalistas, :id_sistema_antigo, unique: true
  end
end
