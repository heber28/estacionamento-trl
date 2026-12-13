class AddMonthlyCustomerToTickets < ActiveRecord::Migration[8.1]
  def change
    add_reference :tickets, :monthly_customer, foreign_key: true
  end
end
