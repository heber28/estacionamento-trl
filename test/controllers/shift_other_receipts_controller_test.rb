require "test_helper"

class ShiftOtherReceiptsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @operator = users(:operator)
    @receipt = OtherReceipt.create!(user: @operator, receipt_type: "bath_fee", description: "Caminhoneiro",
      amount: 10, payment_method: "cash")
    sign_in_as users(:admin)
  end

  test "operators cannot correct other receipts" do
    sign_in_as @operator
    get edit_shift_other_receipt_path(@receipt)
    assert_redirected_to root_path
    assert_no_difference("ShiftCorrection.count") do
      patch shift_other_receipt_path(@receipt), params: { other_receipt: { amount: "50" }, reason: "x" }
      delete shift_other_receipt_path(@receipt), params: { reason: "x" }
    end
    assert_equal 10, @receipt.reload.amount
    get new_shift_closing_path
    assert_select "a[href=?]", edit_shift_other_receipt_path(@receipt), count: 0
  end

  test "changes a receipt in a closed shift and recalculates it" do
    closing = close_shift # dinheiro esperado: 20 do ticket + 10
    assert_equal 30, closing.expected_cash
    get shift_closing_path(closing)
    assert_select "a[href=?]", edit_shift_other_receipt_path(@receipt), text: "Corrigir"

    get edit_shift_other_receipt_path(@receipt)
    assert_response :success
    assert_select "input[name='other_receipt[amount]'][value=?]", "10,00"

    patch shift_other_receipt_path(@receipt), params: { reason: "Era Pix, com documento",
      other_receipt: { receipt_type: "collection_document", document_number: "777", description: "", amount: "12,50", payment_method: "pix" } }
    assert_redirected_to closing

    @receipt.reload
    assert @receipt.collection_document?
    assert @receipt.pix?
    assert_equal "777", @receipt.document_number
    assert_equal BigDecimal("12.5"), @receipt.amount
    closing.reload
    assert_equal 20, closing.expected_cash
    assert_equal BigDecimal("12.5"), closing.expected_pix
    assert_equal 30, closing.counted_cash

    correction = ShiftCorrection.last
    assert correction.receipt_changed?
    assert_equal @receipt.id, correction.other_receipt_id
    assert_nil correction.ticket_id

    follow_redirect!
    assert_select ".shift-corrections td", text: "Outro recebimento"
    assert_select ".shift-corrections td", text: money_text("Taxa de banho, Caminhoneiro: %s (Dinheiro)", 10)
    assert_select ".shift-corrections td", text: money_text("Documento de arrecadação nº 777: %s (Pix)", 12.5)
    assert_select ".shift-corrections td", text: "Era Pix, com documento"
  end

  test "invalid change keeps the receipt" do
    close_shift
    [ { other_receipt: { amount: "abc" }, reason: "x" },
      { other_receipt: { amount: "0" }, reason: "x" },
      { other_receipt: { payment_method: "cheque" }, reason: "x" },
      { other_receipt: { receipt_type: "" }, reason: "x" },
      { other_receipt: { amount: "15" }, reason: " " } ].each do |params|
      assert_no_difference("ShiftCorrection.count", params.inspect) { patch shift_other_receipt_path(@receipt), params: params }
      assert_response :unprocessable_content
      assert_select ".alert-error"
    end
    @receipt.reload
    assert_equal 10, @receipt.amount
    assert @receipt.cash?
    assert @receipt.bath_fee?
  end

  test "removes a receipt from a closed shift and keeps the record" do
    closing = close_shift
    assert_no_difference("OtherReceipt.count") { delete shift_other_receipt_path(@receipt), params: { reason: "" } }
    assert_response :unprocessable_content

    assert_difference("OtherReceipt.count" => -1, "ShiftCorrection.count" => 1) do
      delete shift_other_receipt_path(@receipt), params: { reason: "Lançado em dobro" }
    end
    assert_redirected_to closing
    closing.reload
    assert_equal 20, closing.expected_cash
    assert_equal 1, closing.receipts_count
    assert ShiftCorrection.last.receipt_removed?

    follow_redirect!
    assert_select ".shift-corrections td", text: "Lançado em dobro"
  end

  test "closed receipt in the daily list links to the correction" do
    close_shift
    get other_receipts_path
    assert_select "##{dom_id(@receipt)}", text: /Turno fechado/
    assert_select "##{dom_id(@receipt)} a[href=?]", edit_shift_other_receipt_path(@receipt), text: "Corrigir"
  end

  test "corrects a receipt of the open shift" do
    delete shift_other_receipt_path(@receipt), params: { reason: "Engano" }
    assert_redirected_to new_shift_closing_path(user_id: @operator.id)
    follow_redirect!
    assert_select ".shift-count-other", text: "0 recebimentos"
    assert_select ".shift-corrections td", text: "Engano"
  end

  private
    def close_shift
      ShiftClosing.create!(user: @operator, counted_cash: 30)
    end
end
