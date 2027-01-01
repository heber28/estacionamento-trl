require "test_helper"

class ValoresIniciaisControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as usuarios(:admin) }

  test "operators have no access" do
    sign_in_as usuarios(:operator)
    get new_valor_inicial_path
    assert_redirected_to root_path
    assert_no_difference("ValorInicial.count") { create_initial }
  end

  test "initial amount is pending, goes into a deposit and then cannot be deleted" do
    get new_valor_inicial_path
    assert_response :success
    create_initial
    initial = ValorInicial.last
    assert_equal BigDecimal("1500.5"), initial.amount
    assert_equal usuarios(:admin), initial.user
    follow_redirect!
    assert_select ".deposit-pending strong", text: money(1500.5)
    assert_select "##{dom_id(initial)}", text: /Sistema anterior/

    post depositos_bancarios_path, params: { deposito_bancario: {
      amount: "1500,50", deposited_on: Date.current.iso8601, initial_amount_ids: [ initial.id ] } }
    follow_redirect!
    assert_select ".cash-difference.ok"
    assert_select "##{dom_id(initial)}"
    get depositos_bancarios_path
    assert_select ".deposit-pending strong", text: money(0)

    assert_no_difference("ValorInicial.count") { delete valor_inicial_path(initial) }
    assert_match(/já foi depositado/, flash[:alert])
  end

  test "rejects invalid values" do
    { { amount: "" } => /não pode ficar em branco/, { amount: "abc" } => /não é um número/,
      { amount: "0" } => /maior que 0/, { dated_on: Date.tomorrow.iso8601 } => /não pode ser no futuro/ }.each do |values, message|
      assert_no_difference("ValorInicial.count") { create_initial(**values) }
      assert_response :unprocessable_content
      assert_select ".alert-error", text: message
    end
  end

  test "deletes a pending initial amount" do
    create_initial
    assert_difference("ValorInicial.count", -1) { delete valor_inicial_path(ValorInicial.last) }
    assert_redirected_to depositos_bancarios_path
  end

  private
    def create_initial(**values)
      post valores_iniciais_path, params: { valor_inicial: {
        amount: "1.500,50", dated_on: Date.current.iso8601, description: "Sistema anterior", **values } }
    end
end
