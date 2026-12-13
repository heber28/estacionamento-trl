require "test_helper"

class ShiftClosingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @operator = users(:operator)
    sign_in_as @operator
  end

  test "closing screen hides the expected amounts" do
    get new_shift_closing_path
    assert_response :success
    assert_select ".shift-count-parking", text: "1 recebimento"
    assert_select ".shift-count-sales", text: "1 recebimento"
    assert_select ".shift-count-monthly", text: "0 recebimentos"
    assert_select "input[name='shift_closing[counted_cash]']"
    assert_no_match "R$ 20,00", response.body
    assert_no_match "R$ 8,00", response.body
  end

  test "closes the shift and shows the difference" do
    assert_difference("ShiftClosing.count") do
      post shift_closings_path, params: { shift_closing: { counted_cash: "R$ 17,50", notes: "Faltou troco" } }
    end
    closing = ShiftClosing.last
    assert_redirected_to closing
    assert_equal @operator, closing.user
    assert_equal BigDecimal("17.5"), closing.counted_cash
    assert_equal "Faltou troco", closing.notes

    follow_redirect!
    assert_select ".cash-difference.error", text: /Falta de R\$ 2,50/
    assert_select ".shift-totals tr.total-row td", text: "R$ 28,00"
    assert_select "h2", text: "Saídas de tickets"
    assert_select "h2", text: "Vendas de produtos"

    # Comprovante para impressora de 80 mm
    assert_select ".shift-receipt.print-only" do
      assert_select ".receipt-lines dd", text: @operator.name
      assert_select ".receipt-lines dd.receipt-total", text: "R$ 28,00"
      assert_select ".receipt-lines dd.receipt-total", text: "Falta de R$ 2,50"
      assert_select ".receipt-notes", text: "Faltou troco"
    end
  end

  test "next closing starts after the previous one" do
    post shift_closings_path, params: { shift_closing: { counted_cash: "20" } }
    get new_shift_closing_path
    assert_select ".shift-count-parking", text: "0 recebimentos"

    post shift_closings_path, params: { shift_closing: { counted_cash: "0" } }
    follow_redirect!
    assert_select ".cash-difference.ok", text: /Confere/
  end

  test "rejects blank or invalid counted cash" do
    assert_no_difference("ShiftClosing.count") do
      post shift_closings_path, params: { shift_closing: { counted_cash: "" } }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Dinheiro em caixa não pode ficar em branco/

    post shift_closings_path, params: { shift_closing: { counted_cash: "abc" } }
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Dinheiro em caixa não é um número/
  end

  test "operators see only their own closings" do
    own = ShiftClosing.create!(user: @operator, counted_cash: 20)
    other = ShiftClosing.create!(user: users(:admin), counted_cash: 0)

    get shift_closings_path
    assert_select "##{dom_id(own)}"
    assert_select "##{dom_id(other)}", 0
    assert_select "select[name=user_id]", 0

    get shift_closing_path(other)
    assert_redirected_to shift_closings_path
  end

  test "admin sees every closing and filters by operator" do
    own = ShiftClosing.create!(user: @operator, counted_cash: 20)
    other = ShiftClosing.create!(user: users(:admin), counted_cash: 0)
    sign_in_as users(:admin)

    get shift_closings_path
    assert_select "##{dom_id(own)}"
    assert_select "##{dom_id(other)}"

    get shift_closings_path(user_id: @operator.id)
    assert_select "##{dom_id(other)}", 0

    get shift_closing_path(own)
    assert_response :success
  end

  test "receipts in a closed shift cannot be cancelled" do
    sale = sales(:yesterday)
    payment = monthly_customers(:maria).payments.last
    ShiftClosing.create!(user: @operator, counted_cash: 20)
    ShiftClosing.create!(user: users(:admin), counted_cash: 0)
    sign_in_as users(:admin)

    get history_tickets_path(date: sale.sold_at.to_date)
    assert_select "##{dom_id(sale)} button", text: "Cancelar", count: 0
    assert_select "##{dom_id(sale)}", text: /Turno fechado/

    assert_no_difference("Sale.count") do
      delete sale_path(sale)
    end
    assert_equal "Não é possível: esse recebimento já entrou no fechamento de turno de Otávio Operador.", flash[:alert]

    get monthly_customer_payments_path(monthly_customers(:maria))
    assert_select "button", text: "Estornar", count: 0
    assert_no_difference("MonthlyPayment.count") do
      delete monthly_customer_payment_path(monthly_customers(:maria), payment)
    end
    assert_match(/fechamento de turno de Ana Admin/, flash[:alert])
  end

  test "admin closes another operator's shift" do
    sign_in_as users(:admin)
    get new_shift_closing_path(user_id: @operator.id)
    assert_response :success
    assert_select ".shift-operator", text: @operator.name
    assert_select ".shift-count-parking", text: "1 recebimento"
    assert_select "form[action=?]", shift_closings_path(user_id: @operator.id)

    assert_difference("ShiftClosing.count") do
      post shift_closings_path(user_id: @operator.id), params: { shift_closing: { counted_cash: "20" } }
    end
    closing = ShiftClosing.last
    assert_equal @operator, closing.user
    assert_equal users(:admin), closing.closed_by
    assert_equal 20, closing.expected_cash
    assert_equal "Turno de Otávio Operador fechado.", flash[:notice]

    follow_redirect!
    assert_select ".shift-closed-by", text: /Fechado por Ana Admin/

    get shift_closings_path
    assert_select "##{dom_id(closing)}", text: /fechado por Ana Admin/
  end

  test "own closing records the operator as closer" do
    post shift_closings_path, params: { shift_closing: { counted_cash: "20" } }
    closing = ShiftClosing.last
    assert_equal @operator, closing.closed_by
    assert_equal "Turno fechado.", flash[:notice]
    follow_redirect!
    assert_select ".shift-closed-by", 0
  end

  test "operators cannot close someone else's shift" do
    get new_shift_closing_path(user_id: users(:admin).id)
    assert_select ".shift-operator", text: @operator.name
    assert_select "select[name=user_id]", 0

    post shift_closings_path(user_id: users(:admin).id), params: { shift_closing: { counted_cash: "0" } }
    assert_equal @operator, ShiftClosing.last.user
  end
end
