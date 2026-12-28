require "test_helper"

class MonthlyTicketTest < ActiveSupport::TestCase
  setup { @maria = mensalistas(:maria) }

  def enter(customer = @maria, at: 5.hours.ago)
    Ticket.create(entry_user: usuarios(:operator), monthly_customer: customer, entered_at: at)
  end

  test "mensalista enters and leaves without charge" do
    ticket = enter
    assert ticket.persisted?
    assert ticket.monthly?
    assert_equal 0, ticket.amount_at

    assert ticket.check_out(at: Time.current, user: usuarios(:operator))
    ticket.reload
    assert_equal 0, ticket.amount_due
    assert_equal 0, ticket.amount
    assert_empty ticket.payments
    assert_not ticket.discounted?
  end

  test "inactive mensalista cannot enter" do
    ticket = enter(mensalistas(:former))
    assert_not ticket.persisted?
    assert ticket.errors.of_kind?(:base, :monthly_customer_inactive)
  end

  test "mensalista already parked cannot enter again" do
    first = enter
    second = enter
    assert_not second.persisted?
    assert_includes second.errors.full_messages.join, first.number

    first.check_out(at: Time.current, user: usuarios(:operator))
    assert enter.persisted?
  end

  test "mensalista ticket does not accept payments or agreement" do
    ticket = enter
    assert_not ticket.check_out(at: Time.current, user: usuarios(:operator), payments: { "cash" => 10 })
    assert ticket.errors.of_kind?(:base, :monthly_with_payments)

    ticket = Ticket.find(ticket.id)
    assert_not ticket.check_out(at: Time.current, user: usuarios(:operator), agreement: convenios(:acme))
    assert ticket.errors.of_kind?(:base, :monthly_with_agreement)
  end
end
