class CreateShiftCorrections < ActiveRecord::Migration[8.1]
  def change
    create_table :shift_corrections do |t|
      t.references :admin, null: false, foreign_key: { to_table: :users }
      t.references :operator, null: false, foreign_key: { to_table: :users }, index: false
      t.integer :ticket_id, null: false # sem chave estrangeira: o ticket pode ter sido apagado
      t.integer :kind, null: false
      t.string :reason, null: false
      t.datetime :exited_at, null: false # saída do ticket: define o turno
      t.json :before_data
      t.json :after_data

      t.timestamps
    end
    add_index :shift_corrections, [ :operator_id, :exited_at ]
  end
end
