class AddDocumentNumberToOtherReceipts < ActiveRecord::Migration[8.1]
  def change
    add_column :other_receipts, :document_number, :string
  end
end
