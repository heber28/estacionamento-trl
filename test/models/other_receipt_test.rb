require "test_helper"

class OtherReceiptTest < ActiveSupport::TestCase
  test "valid receipt with normalized description and current time" do
    receipt = OtherReceipt.create!(user: users(:operator), description: "  Chave   perdida ", amount: 30,
      payment_method: "pix")
    assert_equal "Chave perdida", receipt.description
    assert_in_delta Time.current, receipt.received_at, 1
  end

  test "requires description and a positive amount" do
    receipt = OtherReceipt.new(user: users(:operator), description: " ", amount: 0)
    assert_not receipt.valid?
    assert receipt.errors.of_kind?(:payment_method, :inclusion)
    assert receipt.errors.of_kind?(:description, :blank)
    assert receipt.errors.of_kind?(:amount, :greater_than)
  end
end
