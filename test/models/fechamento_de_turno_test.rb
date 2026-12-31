require "test_helper"

class FechamentoDeTurnoTest < ActiveSupport::TestCase
  setup do
    @operator = usuarios(:operator)
    # Recebimentos do operador nas fixtures: saída do ticket "discounted"
    # (R$ 20,00 em dinheiro, há 30 min).
  end

  test "first closing covers everything the operator received" do
    closing = FechamentoDeTurno.create!(user: @operator, counted_cash: 18)

    assert_nil closing.opened_at
    assert_equal 20, closing.expected_cash
    assert_equal 0, closing.expected_pix
    assert_equal 0, closing.expected_debit
    assert_equal 0, closing.expected_credit
    assert_equal 20, closing.expected_total
    assert_equal 1, closing.receipts_count
    assert_equal(-2, closing.cash_difference)
  end

  test "next closing starts where the previous ended" do
    first = FechamentoDeTurno.create!(user: @operator, counted_cash: 20, closed_at: 10.minutes.ago)
    PagamentoMensalista.create!(monthly_customer: mensalistas(:maria), user: @operator, amount: 350,
      payment_method: "debit", reference_month: 1.month.from_now.to_date.beginning_of_month, paid_at: Time.current)

    OutroRecebimento.create!(user: @operator, receipt_type: "bath_fee", description: "Chave perdida", amount: 8, payment_method: "cash")
    OutroRecebimento.create!(user: @operator, receipt_type: "bath_fee", description: "Aluguel de vaga", amount: 40, payment_method: "credit")

    closing = FechamentoDeTurno.create!(user: @operator, counted_cash: 10)

    assert_equal first.closed_at, closing.opened_at
    assert_equal 8, closing.expected_cash
    assert_equal 350, closing.expected_debit
    assert_equal 0, closing.expected_pix
    assert_equal 40, closing.expected_credit
    assert_equal 3, closing.receipts_count
    assert_equal 2, closing.cash_difference
    assert_equal({ parking: {}, monthly: { "debit" => 350 }, other: { "cash" => 8, "credit" => 40 } }, closing.receipts.totals_by_source)
  end

  test "only counts the operator's own receipts" do
    closing = FechamentoDeTurno.create!(user: usuarios(:admin), counted_cash: 0)
    assert_equal 15 + 3 * 350, closing.expected_pix # ticket "finished" e mensalidades da Maria
    assert_equal 0, closing.expected_cash
  end

  test "receipt at the exact closing time belongs to that closing" do
    closing = FechamentoDeTurno.create!(user: @operator, counted_cash: 20)
    assert FechamentoDeTurno.covers?(@operator, closing.closed_at)
    assert_not FechamentoDeTurno.covers?(@operator, closing.closed_at + 1.second)
    assert_not FechamentoDeTurno.covers?(usuarios(:admin), 1.year.ago)
  end

  test "counted cash is required and not negative" do
    closing = FechamentoDeTurno.new(user: @operator, counted_cash: -1)
    assert_not closing.valid?
    assert closing.errors.of_kind?(:counted_cash, :greater_than_or_equal_to)

    closing.counted_cash = nil
    assert_not closing.valid?
  end

  test "cannot close before the previous closing" do
    previous = FechamentoDeTurno.create!(user: @operator, counted_cash: 20)
    closing = FechamentoDeTurno.new(user: @operator, counted_cash: 0, closed_at: previous.closed_at - 1.minute)
    assert_not closing.valid?
    assert closing.errors.added?(:closed_at, :before_previous)
  end

  test "forgotten shift is closed at its last receipt after 5 hours" do
    last_exit = tickets(:discounted).exited_at
    old_session = @operator.sessions.create!(created_at: last_exit - 1.hour)
    new_session = @operator.sessions.create!(created_at: last_exit + 4.hours)

    travel_to last_exit + 5.hours - 1.minute
    assert_no_difference("@operator.shift_closings.count") { FechamentoDeTurno.close_forgotten }

    travel_to last_exit + 5.hours + 1.minute
    assert_difference("@operator.shift_closings.count", 1) { 2.times { FechamentoDeTurno.close_forgotten } }

    closing = FechamentoDeTurno.last_for(@operator)
    assert closing.automatic?
    assert closing.uncounted?
    assert_equal last_exit, closing.closed_at
    assert_equal 20, closing.expected_cash
    assert_nil closing.counted_cash
    assert_nil closing.cash_difference
    assert_not Sessao.exists?(old_session.id)
    assert Sessao.exists?(new_session.id)
    assert_nothing_raised { closing.recalculate! }
  end

  test "any receipt keeps the shift open" do
    travel_to tickets(:discounted).exited_at + 6.hours
    OutroRecebimento.create!(user: @operator, receipt_type: "bath_fee", amount: 8, payment_method: "cash", received_at: 1.hour.ago)
    assert_no_difference("@operator.shift_closings.count") { FechamentoDeTurno.close_forgotten }
  end
end
