require "test_helper"

class TicketTest < ActiveSupport::TestCase
  test "entry uses the active price table" do
    travel_to Time.zone.local(2026, 12, 12, 10, 0) do
      ticket = Ticket.create!(entry_user: users(:operator))
      assert_equal price_tables(:current), ticket.price_table
      assert_equal Time.current, ticket.entered_at
      assert ticket.parked?
    end
  end

  test "entry fails without an active price table" do
    price_tables(:current).update!(active: false)
    ticket = Ticket.new(entry_user: users(:operator))
    assert_not ticket.valid?
    assert ticket.errors.of_kind?(:base, :no_active_price_table)
  end

  test "parked tickets keep their price table when another is activated" do
    ticket = tickets(:parked)
    price_tables(:alternative).update!(active: true)
    assert_equal price_tables(:current), ticket.reload.price_table
  end

  test "number is zero-padded id plus check digit" do
    ticket = Ticket.new(id: 142)
    assert_equal "000142-8", ticket.number
  end

  test "finds by number in any accepted format" do
    ticket = tickets(:parked)
    check = CheckDigit.compute(ticket.id)
    [ ticket.number, ticket.number.delete("-"), "#{ticket.id}-#{check}", " #{ticket.id} - #{check} " ].each do |typed|
      assert_equal ticket, Ticket.find_by_number(typed), typed
    end
  end

  test "rejects numbers with wrong or missing check digit" do
    assert_equal 142, Ticket.id_from_number("000142-8")
    assert_nil Ticket.id_from_number("000142-7") # dígito errado
    assert_nil Ticket.id_from_number("000124-8") # dígitos trocados
    assert_equal 142, Ticket.id_from_number("142-8")
    assert_equal 142, Ticket.id_from_number("0001428")
    assert_nil Ticket.id_from_number("1428")     # curto e sem hífen: ambíguo
    assert_nil Ticket.id_from_number("000142")   # esqueceu o dígito
    assert_nil Ticket.id_from_number("000014-2-")
    assert_nil Ticket.id_from_number("abc")
    assert_nil Ticket.id_from_number("")
    assert_nil Ticket.id_from_number("0-0")
  end

  test "numbers are not reused after cancelling the last ticket" do
    last = Ticket.create!(entry_user: users(:operator))
    last.destroy!
    assert_operator Ticket.create!(entry_user: users(:operator)).id, :>, last.id
  end

  test "check out charges according to the price table" do
    ticket = tickets(:parked) # tolerância 15, R$10 1ª hora, R$5/h
    exit_time = ticket.entered_at + 2.hours + 1.minute

    assert ticket.check_out(at: exit_time, payment_method: "cash", user: users(:operator))
    ticket.reload
    assert ticket.checked_out?
    assert_equal exit_time.to_i, ticket.exited_at.to_i
    assert_equal BigDecimal("20"), ticket.amount
    assert ticket.cash?
  end

  test "check out within tolerance is free" do
    ticket = tickets(:parked_recent)
    assert ticket.check_out(at: ticket.entered_at + 10.minutes, payment_method: "pix", user: users(:operator))
    assert_equal 0, ticket.reload.amount
  end

  test "check out requires a payment method" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payment_method: nil, user: users(:operator))
    assert ticket.errors.of_kind?(:payment_method, :blank)
  end

  test "check out rejects invalid payment method" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payment_method: "bitcoin", user: users(:operator))
    assert ticket.errors.of_kind?(:payment_method, :inclusion)
  end

  test "check out cannot happen twice" do
    ticket = tickets(:finished)
    assert_not ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator))
    assert_equal BigDecimal("15"), ticket.reload.amount
  end

  test "entry requires the operator" do
    ticket = Ticket.new
    assert_not ticket.valid?
    assert ticket.errors.of_kind?(:entry_user, :blank)
  end

  test "check out records the operator" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payment_method: "cash", user: users(:admin))
    assert_equal users(:admin), ticket.reload.exit_user
  end

  test "check out requires the operator" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payment_method: "cash", user: nil)
    assert ticket.errors.of_kind?(:exit_user, :blank)
  end

  test "full payment by default" do
    ticket = tickets(:parked) # 90 min → R$ 15
    assert ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator))
    ticket.reload
    assert_equal BigDecimal("15"), ticket.amount_due
    assert_equal BigDecimal("15"), ticket.amount
    assert_not ticket.discounted?
    assert_nil ticket.discount_reason
  end

  test "paying less requires a reason" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator),
                                amount_paid: BigDecimal("12"))
    assert ticket.errors.of_kind?(:discount_reason, :blank)
  end

  test "paying less with a reason records the discount" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator),
                            amount_paid: BigDecimal("12"), discount_reason: "  Cliente sem troco ")
    ticket.reload
    assert_equal BigDecimal("15"), ticket.amount_due
    assert_equal BigDecimal("12"), ticket.amount
    assert_equal BigDecimal("3"), ticket.discount
    assert_equal "Cliente sem troco", ticket.discount_reason
    assert_includes Ticket.discounted, ticket
  end

  test "cannot pay more than due" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator),
                                amount_paid: BigDecimal("16"))
    assert ticket.errors.of_kind?(:amount, :above_due)
  end

  test "cannot pay a negative amount" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator),
                                amount_paid: BigDecimal("-1"), discount_reason: "x")
    assert ticket.errors.of_kind?(:amount, :greater_than_or_equal_to)
  end

  test "full waiver needs a reason but no payment method" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payment_method: "", user: users(:operator),
                            amount_paid: BigDecimal("0"), discount_reason: "Cortesia")
    ticket.reload
    assert_equal 0, ticket.amount
    assert_nil ticket.payment_method
  end

  test "reason is dropped when paying in full" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payment_method: "pix", user: users(:operator),
                            amount_paid: BigDecimal("15"), discount_reason: "sem motivo")
    assert_nil ticket.reload.discount_reason
  end

  test "agreement free time is subtracted before pricing" do
    ticket = tickets(:parked) # 90 min; tabela: 10 até 1h, +5 por hora, tolerância 15 min
    assert ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator),
                            agreement: agreements(:acme)) # 1h abonada → 30 min cobrados
    ticket.reload
    assert_equal agreements(:acme), ticket.agreement
    assert_equal 60, ticket.agreement_free_minutes
    assert_equal BigDecimal("10"), ticket.amount_due
    assert_equal BigDecimal("10"), ticket.amount
    assert_not ticket.discounted?
  end

  test "tolerance applies to the time left after the agreement" do
    ticket = Ticket.create!(entry_user: users(:operator), entered_at: 70.minutes.ago)
    assert ticket.check_out(at: Time.current, payment_method: "", user: users(:operator),
                            agreement: agreements(:acme)) # sobram 10 min, dentro da tolerância
    assert_equal 0, ticket.reload.amount_due
  end

  test "agreement covering the whole stay is free" do
    ticket = tickets(:parked)
    agreement = Agreement.create!(company_name: "Generosa", free_minutes: 180)
    assert ticket.check_out(at: Time.current, payment_method: "", user: users(:operator), agreement: agreement)
    assert_equal 0, ticket.reload.amount
    assert_nil ticket.payment_method
  end

  test "keeps the free time even if the agreement changes later" do
    ticket = tickets(:parked)
    ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator), agreement: agreements(:acme))
    agreements(:acme).update!(free_minutes: 120)
    assert_equal 60, ticket.reload.agreement_free_minutes
    assert_equal BigDecimal("10"), ticket.amount_due
  end

  test "inactive agreement is rejected" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payment_method: "cash", user: users(:operator),
                                agreement: agreements(:inactive))
    assert ticket.errors.of_kind?(:agreement, :inactive)
  end
end
