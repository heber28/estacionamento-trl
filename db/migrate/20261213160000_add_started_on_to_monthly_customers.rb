class AddStartedOnToMonthlyCustomers < ActiveRecord::Migration[8.1]
  def up
    add_column :monthly_customers, :started_on, :date
    execute "UPDATE monthly_customers SET started_on = DATE(created_at)"
    change_column_null :monthly_customers, :started_on, false
  end

  def down
    remove_column :monthly_customers, :started_on
  end
end
