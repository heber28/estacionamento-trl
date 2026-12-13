class MovePaymentMethodToPayments < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      INSERT INTO payments (ticket_id, payment_method, amount, created_at, updated_at)
      SELECT id, payment_method, amount, exited_at, exited_at
      FROM tickets
      WHERE payment_method IS NOT NULL AND amount > 0
    SQL
    remove_column :tickets, :payment_method
  end

  def down
    add_column :tickets, :payment_method, :integer
    # Pagamentos divididos voltam como a forma de maior valor
    execute <<~SQL
      UPDATE tickets SET payment_method = (
        SELECT payment_method FROM payments
        WHERE payments.ticket_id = tickets.id
        ORDER BY amount DESC, id LIMIT 1
      )
    SQL
    execute "DELETE FROM payments"
  end
end
