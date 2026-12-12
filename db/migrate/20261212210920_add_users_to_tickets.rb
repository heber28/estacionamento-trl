class AddUsersToTickets < ActiveRecord::Migration[8.1]
  def change
    add_reference :tickets, :entry_user, foreign_key: { to_table: :users }
    add_reference :tickets, :exit_user, foreign_key: { to_table: :users }
  end
end
