class AddReceiptTypeToOtherReceipts < ActiveRecord::Migration[8.1]
  def change
    # Nulo nos lançados antes de existir o tipo; obrigatório nos novos (no modelo)
    add_column :other_receipts, :receipt_type, :integer
  end
end
