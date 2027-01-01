require "test_helper"

class DepositosBancariosControllerTest < ActionDispatch::IntegrationTest
  setup do
    @closing = FechamentoDeTurno.create!(user: usuarios(:operator), counted_cash: 20)
    sign_in_as usuarios(:admin)
  end

  test "operators have no access" do
    sign_in_as usuarios(:operator)
    get root_path
    assert_select "nav a", text: "Depósitos", count: 0
    get depositos_bancarios_path
    assert_redirected_to root_path
    assert_no_difference("DepositoBancario.count") { register }
    assert_redirected_to root_path
  end

  test "registers a deposit and moves the shift to the history" do
    get depositos_bancarios_path
    assert_select ".deposit-pending strong", text: money(20)
    assert_select ".pending-shifts ##{dom_id(@closing)}"

    register(amount: "R$ 18,50", notes: "Comprovante 123")
    deposit = DepositoBancario.last
    assert_redirected_to deposit
    assert_equal BigDecimal("18.5"), deposit.amount
    assert_equal usuarios(:admin), deposit.user
    follow_redirect!
    assert_select ".cash-difference.error", text: money_text("%s a menos", 1.5)
    assert_select "##{dom_id(@closing)}"
    assert_select ".shift-notes", text: /Comprovante 123/

    get depositos_bancarios_path
    assert_select ".deposit-pending strong", text: money(0)
    assert_select ".deposits ##{dom_id(deposit)}", text: /#{I18n.l Date.current}/

    get fechamento_de_turno_path(@closing)
    assert_select ".shift-deposit a[href=?]", deposito_bancario_path(deposit)
  end

  test "invalid deposit keeps what was typed" do
    { "" => /não pode ficar em branco/, "abc" => /não é um número/, "0" => /maior que 0/ }.each do |amount, message|
      assert_no_difference("DepositoBancario.count") { register(amount: amount) }
      assert_response :unprocessable_content
      assert_select ".alert-error", text: message
      assert_select "input[type=checkbox][value='#{@closing.id}'][checked]"
    end

    register(shift_closing_ids: [])
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Marque pelo menos um turno/

    register(deposited_on: "xx")
    assert_select ".alert-error", text: /Data do depósito não pode ficar em branco/
  end

  test "history filters by month" do
    register
    deposit = DepositoBancario.last
    get depositos_bancarios_path(mes: 1.month.ago.strftime("%Y-%m"))
    assert_select "##{dom_id(deposit)}", 0
    get depositos_bancarios_path(mes: "invalido")
    assert_select "##{dom_id(deposit)}"
  end

  test "deleting returns the shift to the pending list" do
    register
    assert_difference("DepositoBancario.count", -1) { delete deposito_bancario_path(DepositoBancario.last) }
    follow_redirect!
    assert_select ".pending-shifts ##{dom_id(@closing)}"
  end

  private
    def register(**attributes)
      post depositos_bancarios_path, params: { deposito_bancario: {
        amount: "20", deposited_on: Date.current.iso8601, shift_closing_ids: [ @closing.id ], **attributes
      } }
    end
end
