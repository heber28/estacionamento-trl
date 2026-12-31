require "test_helper"

class OutroRecebimentoTest < ActiveSupport::TestCase
  test "valid receipt with normalized description and current time" do
    receipt = OutroRecebimento.create!(user: usuarios(:operator), description: "  Chave   perdida ", amount: 30,
      payment_method: "pix", receipt_type: "debt_statement")
    assert_equal "Demonstrativo de débito", receipt.human_receipt_type
    assert_equal "Chave perdida", receipt.description
    assert_in_delta Time.current, receipt.received_at, 1
  end

  test "receipt types are offered with their names" do
    assert_equal [ "Taxa de banho", "Demonstrativo de débito", "Documento de arrecadação",
      "Recibo de compensação", "Tarifa de ônibus", "Tarifa de utilização do Terminal" ],
      OutroRecebimento.receipt_type_options.map(&:first)
  end

  test "description is optional" do
    receipt = OutroRecebimento.create!(user: usuarios(:operator), amount: 30, payment_method: "pix", receipt_type: "bath_fee")
    assert_equal "", receipt.description
    assert_equal "Taxa de banho", receipt.label
    receipt.update!(description: "Caminhoneiro")
    assert_equal "Caminhoneiro", receipt.label
  end

  test "document number is optional text" do
    receipt = OutroRecebimento.new(user: usuarios(:operator), amount: 30, payment_method: "pix", receipt_type: "debt_statement",
      document_number: " ")
    assert receipt.valid?
    assert_nil receipt.document_number
    receipt.document_number = " 00123-4 "
    assert_equal "00123-4", receipt.document_number
    receipt.document_number = "1" * 51
    assert_not receipt.valid?
  end

  test "requires type, payment method and a positive amount" do
    receipt = OutroRecebimento.new(user: usuarios(:operator), description: " ", amount: 0)
    assert_not receipt.valid?
    assert receipt.errors.of_kind?(:payment_method, :inclusion)
    assert receipt.errors.of_kind?(:receipt_type, :inclusion)
    assert receipt.errors.of_kind?(:amount, :greater_than)
  end
end
