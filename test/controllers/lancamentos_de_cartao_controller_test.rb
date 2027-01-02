require "test_helper"

class LancamentosDeCartaoControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as usuarios(:admin) }

  test "operators have no access" do
    sign_in_as usuarios(:operator)
    get lancamentos_de_cartao_path
    assert_redirected_to root_path
    assert_no_difference("LancamentoDeCartao.count") { create_entry }
  end

  test "creates an entry, lists it in its month and keeps date and card for the next one" do
    get depositos_bancarios_path
    assert_select "a[href=?]", lancamentos_de_cartao_path

    date = Date.current.prev_month
    create_entry(credited_on: date.iso8601)
    entry = LancamentoDeCartao.sole
    assert_equal [ "credit", date, BigDecimal("1234.5"), BigDecimal("34.5"), 1200, usuarios(:admin) ],
      [ entry.payment_method, entry.credited_on, entry.gross_amount, entry.admin_fee, entry.net_amount, entry.user ]

    assert_redirected_to lancamentos_de_cartao_path(mes: date.strftime("%Y-%m"))
    follow_redirect!
    assert_select "##{dom_id(entry)}", text: /Cartão de crédito/
    assert_select ".card-entries tfoot", text: /#{Regexp.escape(money(1200))}/
    assert_select "input[type=date][value=?]", date.iso8601
    assert_select "option[selected][value=credit]"

    get lancamentos_de_cartao_path
    assert_select "##{dom_id(entry)}", 0
  end

  test "rejects invalid values and keeps what was typed" do
    { { gross_amount: "" } => /Valor bruto não é um número/, { admin_fee: "abc" } => /Taxa de administração não é um número/,
      { net_amount: "0" } => /maior que 0/, { net_amount: "1.199,00" } => /não confere/,
      { payment_method: "pix" } => /Cartão não está incluído/, { credited_on: "" } => /não pode ficar em branco/,
      { credited_on: Date.tomorrow.iso8601 } => /não pode ser no futuro/ }.each do |values, message|
      assert_no_difference("LancamentoDeCartao.count") { create_entry(**values) }
      assert_response :unprocessable_content, values.inspect
      assert_select ".alert-error", text: message
    end
    assert_select "input[value='1.234,50']"
  end

  test "deletes an entry" do
    create_entry(admin_fee: "0", net_amount: "1234,50", payment_method: "debit")
    assert_difference("LancamentoDeCartao.count", -1) { delete lancamento_de_cartao_path(LancamentoDeCartao.sole) }
    assert_response :see_other
  end

  private
    def create_entry(**values)
      post lancamentos_de_cartao_path, params: { lancamento_de_cartao: {
        payment_method: "credit", credited_on: Date.current.iso8601,
        gross_amount: "1.234,50", admin_fee: "34,50", net_amount: "1.200,00", **values } }
    end
end
