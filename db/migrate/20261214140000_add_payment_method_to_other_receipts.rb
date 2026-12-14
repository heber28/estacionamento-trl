class AddPaymentMethodToOtherReceipts < ActiveRecord::Migration[8.1]
  def change
    # Os já lançados eram contados como dinheiro (cash = 0)
    add_column :other_receipts, :payment_method, :integer, null: false, default: 0
    change_column_default :other_receipts, :payment_method, from: 0, to: nil
  end
end
