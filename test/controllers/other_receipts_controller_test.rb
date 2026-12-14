require "test_helper"

class OtherReceiptsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @operator = users(:operator)
    sign_in_as @operator
  end

  test "operator registers a receipt" do
    assert_difference("OtherReceipt.count") do
      post other_receipts_path, params: { other_receipt: { description: "Chave perdida", amount: "R$ 25,50", payment_method: "pix" } }
    end
    assert_redirected_to other_receipts_path
    receipt = OtherReceipt.last
    assert_equal @operator, receipt.user
    assert_equal BigDecimal("25.5"), receipt.amount
    assert receipt.pix?

    follow_redirect!
    assert_select ".alert-success", text: money_text("Recebimento de %s registrado.", 25.5)
    assert_select "table.other-receipts td", text: "Chave perdida"
    assert_select "table.other-receipts button", text: "Cancelar", count: 0
  end

  test "invalid amount or missing description is not saved" do
    assert_no_difference("OtherReceipt.count") do
      post other_receipts_path, params: { other_receipt: { description: "Chave", amount: "abc", payment_method: "cash" } }
      assert_response :unprocessable_content
      post other_receipts_path, params: { other_receipt: { description: "", amount: "10", payment_method: "cash" } }
      assert_response :unprocessable_content
      post other_receipts_path, params: { other_receipt: { description: "Chave", amount: "", payment_method: "cash" } }
      assert_response :unprocessable_content
      post other_receipts_path, params: { other_receipt: { description: "Chave", amount: "10", payment_method: "cheque" } }
      assert_response :unprocessable_content
    end
  end

  test "operator sees only own receipts and cannot cancel" do
    mine = OtherReceipt.create!(user: @operator, description: "Meu", amount: 5, payment_method: "cash")
    other = OtherReceipt.create!(user: users(:admin), description: "Do admin", amount: 7, payment_method: "cash")

    get other_receipts_path
    assert_select "##{dom_id(mine)}"
    assert_select "##{dom_id(other)}", 0

    assert_no_difference("OtherReceipt.count") { delete other_receipt_path(mine) }
  end

  test "admin cancels an open receipt but not a closed one" do
    open_receipt = OtherReceipt.create!(user: @operator, description: "Aberto", amount: 5, payment_method: "cash")
    sign_in_as users(:admin)

    assert_difference("OtherReceipt.count", -1) { delete other_receipt_path(open_receipt) }
    assert_match money_text("Recebimento de %s (Aberto) cancelado.", 5), flash[:notice]

    closed = OtherReceipt.create!(user: @operator, description: "Fechado", amount: 5, payment_method: "cash")
    ShiftClosing.create!(user: @operator, counted_cash: 0)
    get history_tickets_path
    assert_select "##{dom_id(closed)}", text: /Turno fechado/
    assert_no_difference("OtherReceipt.count") { delete other_receipt_path(closed) }
    assert_match(/fechamento de turno de Otávio Operador/, flash[:alert])
  end
end
