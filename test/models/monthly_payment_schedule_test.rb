require "test_helper"

class MonthlyPaymentScheduleTest < ActiveSupport::TestCase
  setup do
    travel_to Time.zone.local(2026, 12, 13, 10)
    @customer = Mensalista.create!(name: "Ana Lima", monthly_fee: 280, due_day: 10,
      started_on: Date.new(2026, 10, 20), vehicles_attributes: [ { plate: "DEF5678" } ])
  end

  def pay(customer = @customer)
    customer.receive_payment(amount: customer.monthly_fee, payment_method: "pix", user: usuarios(:operator))
  end

  test "first month to pay is the start month" do
    assert_nil @customer.last_paid_month
    assert_equal Date.new(2026, 10, 1), @customer.next_month_to_pay
    assert_equal Date.new(2026, 10, 10), @customer.next_due_date
  end

  test "overdue months are counted until today" do
    assert @customer.overdue?
    assert_equal [ Date.new(2026, 10, 1), Date.new(2026, 11, 1), Date.new(2026, 12, 1) ], @customer.overdue_months
  end

  test "payments go to the oldest open month" do
    payment = pay
    assert payment.persisted?
    assert_equal Date.new(2026, 10, 1), payment.reference_month
    assert_equal usuarios(:operator), payment.user
    assert_equal Time.current, payment.paid_at

    pay
    assert_equal Date.new(2026, 11, 1), @customer.reload.last_paid_month
    assert @customer.overdue? # dezembro venceu no dia 10

    pay
    assert_not @customer.reload.overdue?
    assert_equal Date.new(2027, 1, 10), @customer.next_due_date
  end

  test "due on the due day is not overdue yet" do
    3.times { pay }
    @customer.reload
    travel_to Date.new(2027, 1, 10)
    assert_not @customer.overdue?
    travel_to Date.new(2027, 1, 11)
    assert @customer.overdue?
  end

  test "due day 31 falls on the last day of short months" do
    @customer.due_day = 31
    assert_equal Date.new(2027, 2, 28), @customer.due_date_for(Date.new(2027, 2, 1))
    assert_equal Date.new(2026, 11, 30), @customer.due_date_for(Date.new(2026, 11, 1))
    assert_equal Date.new(2026, 12, 31), @customer.due_date_for(Date.new(2026, 12, 1))
  end

  test "inactive customers are never overdue" do
    @customer.update!(active: false)
    assert_not @customer.overdue?
  end

  test "payment needs a positive amount and a known method" do
    payment = @customer.receive_payment(amount: 0, payment_method: "pix", user: usuarios(:operator))
    assert_not payment.persisted?
    assert payment.errors.of_kind?(:amount, :greater_than)

    payment = @customer.receive_payment(amount: 10, payment_method: "cheque", user: usuarios(:operator))
    assert_not payment.persisted?
    assert payment.errors.of_kind?(:payment_method, :inclusion)
  end

  test "the same month cannot be paid twice" do
    pay
    duplicate = PagamentoMensalista.new(monthly_customer: @customer, user: usuarios(:operator), reference_month: Date.new(2026, 10, 1),
      amount: 10, payment_method: "cash", paid_at: Time.current)
    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:reference_month, :taken)
  end

  test "only the latest payment is latest" do
    first = pay
    second = pay
    assert_not first.latest?
    assert second.latest?
  end

  test "start date cannot change after a payment" do
    pay
    assert_not @customer.update(started_on: Date.new(2026, 1, 1))
    assert @customer.errors.of_kind?(:started_on, :locked)
  end
end
