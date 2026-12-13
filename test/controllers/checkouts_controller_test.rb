require "test_helper"

class CheckoutsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:operator)
    @ticket = tickets(:parked) # entrou há 90 min → R$ 15,00
  end

  test "shows checkout with the amount due" do
    get new_ticket_checkout_url(@ticket)
    assert_response :success
    assert_select ".amount", text: "R$ 15,00"
  end

  test "checks out with the time shown to the operator" do
    shown_at = 2.minutes.ago

    post ticket_checkout_url(@ticket), params: { exited_at: shown_at.to_i, payment_method: "debit" }

    assert_redirected_to ticket_url(@ticket)
    @ticket.reload
    assert @ticket.checked_out?
    assert_equal shown_at.to_i, @ticket.exited_at.to_i
    assert_equal BigDecimal("15"), @ticket.amount
    assert @ticket.debit?
    assert_equal users(:operator), @ticket.exit_user
  end

  test "asks to confirm again when the shown amount is stale" do
    post ticket_checkout_url(@ticket), params: { exited_at: 30.minutes.ago.to_i, payment_method: "cash" }
    assert_response :unprocessable_content
    assert @ticket.reload.parked?
  end

  test "rejects exit time in the future" do
    post ticket_checkout_url(@ticket), params: { exited_at: 5.minutes.from_now.to_i, payment_method: "cash" }
    assert_response :unprocessable_content
    assert @ticket.reload.parked?
  end

  test "requires a payment method" do
    post ticket_checkout_url(@ticket), params: { exited_at: Time.current.to_i }
    assert_response :unprocessable_content
    assert @ticket.reload.parked?
  end

  test "redirects when ticket is already finished" do
    finished = tickets(:finished)
    get new_ticket_checkout_url(finished)
    assert_redirected_to ticket_url(finished)
  end

  test "shows the amount due prefilled as received" do
    get new_ticket_checkout_url(@ticket)
    assert_select "input[name=amount_paid][value=?]", "15,00"
    assert_select "input[name=discount_reason]"
  end

  test "checks out with a discount" do
    post ticket_checkout_url(@ticket), params: { exited_at: Time.current.to_i, payment_method: "cash",
                                                 amount_paid: "12,50", discount_reason: "Cliente sem troco" }
    assert_redirected_to ticket_url(@ticket)
    @ticket.reload
    assert_equal BigDecimal("15"), @ticket.amount_due
    assert_equal BigDecimal("12.5"), @ticket.amount
    assert_equal "Cliente sem troco", @ticket.discount_reason

    follow_redirect!
    assert_select "dd", text: /Cliente sem troco/
  end

  test "discount without reason is rejected" do
    post ticket_checkout_url(@ticket), params: { exited_at: Time.current.to_i, payment_method: "cash", amount_paid: "10" }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Motivo do desconto não pode ficar em branco"
    assert_select "input[name=amount_paid][value=?]", "10"
    assert @ticket.reload.parked?
  end

  test "amount above due is rejected" do
    post ticket_checkout_url(@ticket), params: { exited_at: Time.current.to_i, payment_method: "cash", amount_paid: "1.000,00" }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Valor recebido não pode ser maior que o valor devido"
  end

  test "invalid amount is rejected" do
    post ticket_checkout_url(@ticket), params: { exited_at: Time.current.to_i, payment_method: "cash", amount_paid: "doze" }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Valor recebido não é um número"
    assert @ticket.reload.parked?
  end

  test "accepts amounts in Brazilian and plain formats" do
    { "R$ 15,00" => "15", "14,5" => "14.5", "13.25" => "13.25" }.each do |typed, expected|
      ticket = Ticket.create!(entry_user: users(:operator), entered_at: 90.minutes.ago)
      post ticket_checkout_url(ticket), params: { exited_at: Time.current.to_i, payment_method: "cash",
                                                  amount_paid: typed, discount_reason: "teste" }
      assert_equal BigDecimal(expected), ticket.reload.amount, typed
    end
  end

  test "lists only active agreements" do
    get new_ticket_checkout_url(@ticket)
    assert_select "select[name=agreement_id] option", 2 # "Sem convênio" + Acme
    assert_select "select[name=agreement_id] option", text: /Acme Ltda/
    assert_select "select[name=agreement_id] option", text: /Antiga/, count: 0
  end

  test "shows the amount due with the agreement applied" do
    get new_ticket_checkout_url(@ticket, agreement_id: agreements(:acme).id)
    assert_select ".amount", text: "R$ 10,00"
    assert_select ".agreement-note", text: /30 min cobrado/
    assert_select "input[type=hidden][name=agreement_id][value=?]", agreements(:acme).id.to_s
    assert_select "input[name=amount_paid][value=?]", "10,00"
  end

  test "ignores an inactive agreement on the checkout screen" do
    get new_ticket_checkout_url(@ticket, agreement_id: agreements(:inactive).id)
    assert_select ".amount", text: "R$ 15,00"
  end

  test "checks out with an agreement" do
    post ticket_checkout_url(@ticket), params: { exited_at: Time.current.to_i, payment_method: "pix",
                                                 agreement_id: agreements(:acme).id }
    assert_redirected_to ticket_url(@ticket)
    @ticket.reload
    assert_equal agreements(:acme), @ticket.agreement
    assert_equal BigDecimal("10"), @ticket.amount

    follow_redirect!
    assert_select "dd", text: /Acme Ltda — 1h abonado/
  end

  test "rejects checkout with an inactive agreement" do
    post ticket_checkout_url(@ticket), params: { exited_at: Time.current.to_i, payment_method: "pix",
                                                 agreement_id: agreements(:inactive).id }
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Convênio está inativo"
    assert @ticket.reload.parked?
  end
end
