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
end
