class AddClosedByToShiftClosings < ActiveRecord::Migration[8.1]
  def change
    add_reference :shift_closings, :closed_by, foreign_key: { to_table: :users }

    # Até aqui cada operador só fechava o próprio turno
    reversible do |direction|
      direction.up { execute "UPDATE shift_closings SET closed_by_id = user_id" }
    end
    change_column_null :shift_closings, :closed_by_id, false
  end
end
