require "test_helper"

class FechamentosDeTurnoResumoTest < ActionDispatch::IntegrationTest
  setup do
    @operator = usuarios(:operator)
    sign_in_as usuarios(:admin)
  end

  test "operators cannot see the report" do
    sign_in_as @operator
    get report_fechamentos_de_turno_path
    assert_redirected_to root_path
    get fechamentos_de_turno_path
    assert_select "a", text: "Resumo do dia", count: 0
  end

  test "summarizes every shift closed in the day" do
    # Operador: 20 em dinheiro (ticket) + 8 em dinheiro (outro) + 40 no crédito; contou 25 (falta 3)
    OutroRecebimento.create!(user: @operator, receipt_type: "bath_fee", amount: 8, payment_method: "cash")
    OutroRecebimento.create!(user: @operator, receipt_type: "debt_statement", amount: 40, payment_method: "credit")
    operator_closing = FechamentoDeTurno.create!(user: @operator, counted_cash: 25)
    # Admin: 15 Pix (ticket) + 3 × 350 Pix (mensalidades); contou 1 (sobra 1)
    admin_closing = FechamentoDeTurno.create!(user: usuarios(:admin), counted_cash: 1)

    get fechamentos_de_turno_path
    assert_select "a[href=?]", report_fechamentos_de_turno_path(date: Date.current), text: "Resumo do dia"

    get report_fechamentos_de_turno_path
    assert_response :success
    assert_select "##{dom_id(operator_closing)} td", text: money(68)
    assert_select "##{dom_id(admin_closing)} td", text: money(1065)
    assert_select ".report-total", text: money(68 + 1065)
    assert_select ".report-difference", text: money_text("Falta de %s", 2)
    assert_select ".day-report-shifts tfoot td", text: money(28) # dinheiro
    assert_select ".day-report-shifts tfoot td", text: money(26) # contado
    assert_select ".day-report-sources tr", text: /Outros.*#{Regexp.escape money(48)}/m
    assert_select ".day-report-sources tr", text: /Mensalidades.*#{Regexp.escape money(1050)}/m
    assert_select ".day-report-open", 0
    assert_select ".day-summary-signatures.print-only p", 2
  end

  test "shows open shifts with receipts today, outside the totals" do
    get report_fechamentos_de_turno_path
    assert_select ".empty", text: /Nenhum turno fechado/
    assert_select ".day-report-open tr", text: /Otávio Operador.*#{Regexp.escape money(20)}/m
    assert_select ".day-report-open a[href=?]", new_fechamento_de_turno_path(user_id: @operator.id)
  end

  test "another day shows only its closings" do
    closing = travel_to(2.days.ago) { FechamentoDeTurno.create!(user: @operator, counted_cash: 0) }
    get report_fechamentos_de_turno_path(date: 2.days.ago.to_date.iso8601)
    assert_select "##{dom_id(closing)}"
    assert_select ".day-report-open", 0

    get report_fechamentos_de_turno_path(date: "invalida")
    assert_response :success
    assert_select "##{dom_id(closing)}", 0
  end
end
