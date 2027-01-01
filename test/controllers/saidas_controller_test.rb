require "test_helper"

class SaidasControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as usuarios(:operator)
    @ticket = tickets(:parked) # entrou há 90 min → R$ 15,00
  end

  test "shows checkout with the amount due" do
    get new_ticket_saida_url(@ticket)
    assert_response :success
    assert_select ".amount", text: money(15)
  end

  test "checks out with the time shown to the operator" do
    shown_at = 2.minutes.ago

    post ticket_saida_url(@ticket), params: { exited_at: shown_at.to_i, payments: { debit: "15,00" } }

    assert_redirected_to ticket_url(@ticket)
    @ticket.reload
    assert @ticket.checked_out?
    assert_equal shown_at.to_i, @ticket.exited_at.to_i
    assert_equal BigDecimal("15"), @ticket.amount
    assert_equal [ "debit" ], @ticket.payments.map(&:payment_method)
    assert_equal usuarios(:operator), @ticket.exit_user
  end

  test "asks to confirm again when the shown amount is stale" do
    post ticket_saida_url(@ticket), params: { exited_at: 30.minutes.ago.to_i, payments: { cash: "15" } }
    assert_response :unprocessable_content
    assert @ticket.reload.parked?
  end

  test "rejects exit time in the future" do
    post ticket_saida_url(@ticket), params: { exited_at: 5.minutes.from_now.to_i, payments: { cash: "15" } }
    assert_response :unprocessable_content
    assert @ticket.reload.parked?
  end

  test "without any payment asks for a discount reason" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Motivo do desconto não pode ficar em branco"
    assert @ticket.reload.parked?
  end

  test "redirects when ticket is already finished" do
    finished = tickets(:finished)
    get new_ticket_saida_url(finished)
    assert_redirected_to ticket_url(finished)
  end

  test "shows one amount field per payment method" do
    get new_ticket_saida_url(@ticket)
    %w[cash debit credit pix].each do |method|
      assert_select "input[name=?]", "payments[#{method}]"
    end
    assert_select "label[for=payments_cash]", text: "Dinheiro"
    assert_select "[data-controller=payments][data-payments-due-value=?]", "15.0"
    assert_select "input[name=discount_reason]"
  end

  test "checks out with the payment split between methods" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i,
                                                 payments: { cash: "10,00", pix: "5", debit: "", credit: "" } }
    assert_redirected_to ticket_url(@ticket)
    @ticket.reload
    assert_equal BigDecimal("15"), @ticket.amount
    assert_equal({ "cash" => BigDecimal("10"), "pix" => BigDecimal("5") },
                 @ticket.payments.to_h { |p| [ p.payment_method, p.amount ] })

    follow_redirect!
    assert_select ".payment-list li", text: money_text("Dinheiro: %s", 10)
    assert_select ".payment-list li", text: money_text("Pix: %s", 5)
  end

  test "split above the amount due is rejected and keeps the typed values" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { cash: "10", credit: "10" } }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Valor recebido não pode ser maior que o valor devido"
    assert_select "input[name=?][value=?]", "payments[cash]", "10"
    assert_select "input[name=?][value=?]", "payments[credit]", "10"
    assert @ticket.reload.parked?
    assert_empty @ticket.payments
  end

  test "checks out with cash tendered and shows the change" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { cash: "15,00" },
                                                 cash_tendered: "50" }
    assert_redirected_to ticket_url(@ticket)
    assert_equal BigDecimal("50"), @ticket.reload.payments.first.tendered

    follow_redirect!
    assert_select "dd", text: money_text("Dinheiro (entregue %s, troco %s)", 50, 35)
  end

  test "invalid cash tendered is rejected" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { cash: "15" },
                                                 cash_tendered: "cinquenta" }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Valor entregue não é um número."
    assert_select "input[name=cash_tendered][value=?]", "cinquenta"
    assert @ticket.reload.parked?
  end

  test "ignores unknown payment methods" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { cash: "15", bitcoin: "5" } }
    assert_redirected_to ticket_url(@ticket)
    assert_equal [ "cash" ], @ticket.reload.payments.map(&:payment_method)
  end

  test "checks out with a discount" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { cash: "12,50" },
                                                 discount_reason: "Cliente sem troco" }
    assert_redirected_to ticket_url(@ticket)
    @ticket.reload
    assert_equal BigDecimal("15"), @ticket.amount_due
    assert_equal BigDecimal("12.5"), @ticket.amount
    assert_equal "Cliente sem troco", @ticket.discount_reason

    follow_redirect!
    assert_select "dd", text: /Cliente sem troco/
  end

  test "discount without reason is rejected" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { cash: "10" } }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Motivo do desconto não pode ficar em branco"
    assert_select "input[name=?][value=?]", "payments[cash]", "10"
    assert @ticket.reload.parked?
  end

  test "amount above due is rejected" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { cash: "1.000,00" } }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Valor recebido não pode ser maior que o valor devido"
  end

  test "invalid amount is rejected" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { pix: "doze" } }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Valor em Pix não é um número."
    assert @ticket.reload.parked?
  end

  test "accepts amounts in Brazilian and plain formats" do
    { "R$ 15,00" => "15", "14,5" => "14.5", "13.25" => "13.25" }.each do |typed, expected|
      ticket = Ticket.create!(entry_user: usuarios(:operator), entered_at: 90.minutes.ago)
      post ticket_saida_url(ticket), params: { exited_at: Time.current.to_i, payments: { cash: typed },
                                                  discount_reason: "teste" }
      assert_equal BigDecimal(expected), ticket.reload.amount, typed
    end
  end

  test "lists only active agreements" do
    get new_ticket_saida_url(@ticket)
    assert_select "select[name=agreement_id] option", 2 # "Sem convênio" + Acme
    assert_select "select[name=agreement_id] option", text: /Acme Ltda/
    assert_select "select[name=agreement_id] option", text: /Antiga/, count: 0
  end

  test "shows the amount due with the agreement applied" do
    travel_to @ticket.entered_at + 90.minutes # não depende da demora da suíte
    get new_ticket_saida_url(@ticket, agreement_id: convenios(:acme).id)
    assert_select ".amount", text: money(10)
    assert_select ".agreement-note", text: /30 min cobrado/
    assert_select "input[type=hidden][name=agreement_id][value=?]", convenios(:acme).id.to_s
    assert_select "[data-controller=payments][data-payments-due-value=?]", "10.0"
  end

  test "ignores an inactive agreement on the checkout screen" do
    get new_ticket_saida_url(@ticket, agreement_id: convenios(:inactive).id)
    assert_select ".amount", text: money(15)
  end

  test "checks out with an agreement" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { pix: "10" },
                                                 agreement_id: convenios(:acme).id }
    assert_redirected_to ticket_url(@ticket)
    @ticket.reload
    assert_equal convenios(:acme), @ticket.agreement
    assert_equal BigDecimal("10"), @ticket.amount

    follow_redirect!
    assert_select "dd", text: /Acme Ltda — 1h abonado/
  end

  test "checks out with an unlimited agreement" do
    agreement = Convenio.create!(company_name: "Hotel Central", unlimited: true)
    get new_ticket_saida_url(@ticket, agreement_id: agreement.id)
    assert_select "select[name=agreement_id] option", text: "Hotel Central (sem limite)"
    assert_select ".agreement-note", text: /toda abonada/
    assert_select ".amount", text: /0,00/

    post ticket_saida_url(@ticket), params: { exited_at: 1.minute.ago.to_i, agreement_id: agreement.id }
    assert_redirected_to ticket_url(@ticket)
    assert_equal 0, @ticket.reload.amount_due
    follow_redirect!
    assert_select "dd", text: /Hotel Central — sem limite/
    get history_tickets_url
    assert_select ".agreement-note", text: /Hotel Central: sem limite/
  end

  test "rejects checkout with an inactive agreement" do
    post ticket_saida_url(@ticket), params: { exited_at: Time.current.to_i, payments: { pix: "15" },
                                                 agreement_id: convenios(:inactive).id }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Convênio está inativo"
    assert @ticket.reload.parked?
  end

  test "mensalista checkout shows no charge and no payment fields" do
    ticket = Ticket.create!(entry_user: usuarios(:operator), monthly_customer: mensalistas(:maria), entered_at: 3.hours.ago)
    get new_ticket_saida_url(ticket)
    assert_response :success
    assert_select ".amount", text: "Sem cobrança"
    assert_select ".monthly-note", text: /Maria Souza/
    assert_select "input[name^=payments]", 0
    assert_select "select[name=agreement_id]", 0
  end

  test "mensalista checks out without payment" do
    ticket = Ticket.create!(entry_user: usuarios(:operator), monthly_customer: mensalistas(:maria), entered_at: 3.hours.ago)
    post ticket_saida_url(ticket), params: { exited_at: 1.minute.ago.to_i, payments: { cash: "10" }, agreement_id: convenios(:acme).id }
    assert_redirected_to ticket_url(ticket)
    ticket.reload
    assert ticket.checked_out?
    assert_equal 0, ticket.amount_due
    assert_equal 0, ticket.amount
    assert_empty ticket.payments
    assert_nil ticket.agreement
  end

  test "mensalista checkout warns about an overdue payment" do
    late = Mensalista.create!(name: "Pedro Atrasado", monthly_fee: 200, due_day: 1,
      started_on: 1.month.ago.to_date, vehicles_attributes: [ { plate: "LAT1234" } ])
    ticket = Ticket.create!(entry_user: usuarios(:operator), monthly_customer: late)
    get new_ticket_saida_url(ticket)
    assert_select ".alert-error a[href=?]", mensalista_pagamentos_path(late), text: "Receber mensalidade"
  end
end
