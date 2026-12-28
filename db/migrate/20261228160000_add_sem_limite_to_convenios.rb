class AddSemLimiteToConvenios < ActiveRecord::Migration[8.1]
  def change
    # Convênio sem limite abona toda a permanência e não tem minutos abonados
    add_column :convenios, :sem_limite, :boolean, default: false, null: false
    change_column_null :convenios, :minutos_abonados, true
  end
end
