require "test_helper"

class FechamentosDeTurnoControllerTest < ActionDispatch::IntegrationTest
  setup do
    @operator = usuarios(:operator)
    sign_in_as @operator
  end

  test "closing screen shows the payments of the shift" do
    OutroRecebimento.create!(user: @operator, receipt_type: "bath_fee", description: "Chave perdida", amount: 12, payment_method: "pix")
    get new_fechamento_de_turno_path
    assert_response :success
    assert_select ".shift-count-parking", text: "1 recebimento"
    assert_select ".shift-count-monthly", text: "0 recebimentos"
    assert_select ".shift-count-other", text: "1 recebimento"
    assert_select ".shift-expected-cash", text: money(20)
    assert_select ".shift-totals tr.total-row td", text: money(32)
    assert_select "h2", text: "Saídas de tickets"
    assert_select "h2", text: "Outros recebimentos"
    assert_select "td", text: "Chave perdida"
    assert_select "input[name='fechamento_de_turno[counted_cash]']"
  end

  test "closes the shift and shows the difference" do
    assert_difference("FechamentoDeTurno.count") do
      post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "R$ 17,50", notes: "Faltou troco" } }
    end
    closing = FechamentoDeTurno.last
    assert_redirected_to closing
    assert_equal @operator, closing.user
    assert_equal BigDecimal("17.5"), closing.counted_cash
    assert_equal "Faltou troco", closing.notes

    follow_redirect!
    assert_select ".cash-difference-text.error", text: money_text("Falta de %s", 2.5)

    # Comprovante para impressora de 80 mm
    assert_select ".shift-receipt.print-only" do
      assert_select ".receipt-lines dd", text: @operator.name
      assert_select ".receipt-lines dd.receipt-total", text: money(20)
      assert_select ".receipt-lines dd.receipt-total", text: money_text("Falta de %s", 2.5)
      assert_select ".receipt-notes", text: "Faltou troco"
    end
  end

  test "next closing starts after the previous one" do
    post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "20" } }
    sign_in_as @operator
    get new_fechamento_de_turno_path
    assert_select ".shift-count-parking", text: "0 recebimentos"

    post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "0" } }
    follow_redirect!
    assert_select ".cash-difference-text.ok", text: /Confere/
  end

  test "rejects blank or invalid counted cash" do
    assert_no_difference("FechamentoDeTurno.count") do
      post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "" } }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Dinheiro em caixa não pode ficar em branco/

    post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "abc" } }
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Dinheiro em caixa não é um número/
  end

  test "operators see only their own closings" do
    own = FechamentoDeTurno.create!(user: @operator, counted_cash: 20)
    other = FechamentoDeTurno.create!(user: usuarios(:admin), counted_cash: 0)

    get fechamentos_de_turno_path
    assert_select "##{dom_id(own)}"
    assert_select "##{dom_id(other)}", 0
    assert_select "select[name=user_id]", 0

    get fechamento_de_turno_path(other)
    assert_redirected_to fechamentos_de_turno_path
  end

  test "admin sees every closing and filters by operator" do
    own = FechamentoDeTurno.create!(user: @operator, counted_cash: 20)
    other = FechamentoDeTurno.create!(user: usuarios(:admin), counted_cash: 0)
    sign_in_as usuarios(:admin)

    get fechamentos_de_turno_path
    assert_select "##{dom_id(own)}"
    assert_select "##{dom_id(other)}"

    get fechamentos_de_turno_path(user_id: @operator.id)
    assert_select "##{dom_id(other)}", 0

    get fechamento_de_turno_path(own)
    assert_response :success
  end

  test "receipts in a closed shift cannot be cancelled" do
    payment = mensalistas(:maria).payments.last
    FechamentoDeTurno.create!(user: usuarios(:admin), counted_cash: 0)
    sign_in_as usuarios(:admin)

    get mensalista_pagamentos_path(mensalistas(:maria))
    assert_select "button", text: "Estornar", count: 0
    assert_no_difference("PagamentoMensalista.count") do
      delete mensalista_pagamento_path(mensalistas(:maria), payment)
    end
    assert_match(/fechamento de turno de Ana Admin/, flash[:alert])
  end

  test "admin closes another operator's shift" do
    sign_in_as usuarios(:admin)
    get new_fechamento_de_turno_path(user_id: @operator.id)
    assert_response :success
    assert_select ".shift-operator", text: @operator.name
    assert_select ".shift-count-parking", text: "1 recebimento"
    assert_select "form[action=?]", fechamentos_de_turno_path(user_id: @operator.id)

    assert_difference("FechamentoDeTurno.count") do
      post fechamentos_de_turno_path(user_id: @operator.id), params: { fechamento_de_turno: { counted_cash: "20" } }
    end
    closing = FechamentoDeTurno.last
    assert_equal @operator, closing.user
    assert_equal usuarios(:admin), closing.closed_by
    assert_equal 20, closing.expected_cash
    assert_equal "Turno de Otávio Operador fechado.", flash[:notice]

    follow_redirect!
    assert_select ".shift-closed-by", text: /Fechado por Ana Admin/ # continua no sistema

    get fechamentos_de_turno_path
    assert_select "##{dom_id(closing)}", text: /fechado por Ana Admin/
  end

  test "own closing records the operator as closer" do
    post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "20" } }
    closing = FechamentoDeTurno.last
    assert_equal @operator, closing.closed_by
    assert_equal "Turno fechado. Você saiu do sistema.", flash[:notice]
    sign_in_as @operator
    get fechamento_de_turno_path(closing)
    assert_select ".shift-totals tr.total-row td", text: money(20)
    assert_select ".shift-closed-by", 0
  end

  test "closing the own shift signs the user out" do
    other = FechamentoDeTurno.create!(user: usuarios(:admin), counted_cash: 0)
    assert_difference("@operator.sessions.count", -1) do
      post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "20" } }
    end
    closing = FechamentoDeTurno.last

    get tickets_path
    assert_redirected_to new_sessao_path
    get fechamento_de_turno_path(other)
    assert_redirected_to new_sessao_path

    # O comprovante continua disponível, sem limite de tempo
    get fechamento_de_turno_path(closing)
    assert_response :success
    assert_select "a", text: "Imprimir comprovante"
    travel 2.hours
    get fechamento_de_turno_path(closing)
    assert_response :success
  end

  test "receipt of the closed shift is gone after another login" do
    post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "20" } }
    closing = FechamentoDeTurno.last
    post sessao_path, params: { username: usuarios(:admin).username, password: "password" }
    delete sessao_path
    get fechamento_de_turno_path(closing)
    assert_redirected_to new_sessao_path
  end

  test "rejected closing keeps the user signed in" do
    post fechamentos_de_turno_path, params: { fechamento_de_turno: { counted_cash: "" } }
    get tickets_path
    assert_response :success
  end

  test "operators cannot close someone else's shift" do
    get new_fechamento_de_turno_path(user_id: usuarios(:admin).id)
    assert_select ".shift-operator", text: @operator.name
    assert_select "select[name=user_id]", 0

    post fechamentos_de_turno_path(user_id: usuarios(:admin).id), params: { fechamento_de_turno: { counted_cash: "0" } }
    assert_equal @operator, FechamentoDeTurno.last.user
  end

  test "forgotten shift is closed on the next request and signs the operator out" do
    @operator.sessions.update_all(created_at: 2.hours.ago)
    travel 6.hours
    get tickets_path
    assert_redirected_to new_sessao_path
    closing = FechamentoDeTurno.last_for(@operator)
    assert closing.automatic?

    sign_in_as usuarios(:admin)
    get fechamento_de_turno_path(closing)
    assert_select ".shift-closed-by", text: /Fechado automaticamente após 4 horas/
    assert_select ".cash-difference", text: /Não contado/

    get fechamentos_de_turno_path(date: closing.closed_at.to_date)
    assert_select "##{dom_id(closing)}", text: /fechado automaticamente.*Não contado/m

    get report_fechamentos_de_turno_path(date: closing.closed_at.to_date)
    assert_response :success
    assert_select "##{dom_id(closing)}", text: /Não contado/
    assert_select ".day-report-note", text: /sem contagem do dinheiro/
  end
end
