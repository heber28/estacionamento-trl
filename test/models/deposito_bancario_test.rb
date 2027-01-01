require "test_helper"

class DepositoBancarioTest < ActiveSupport::TestCase
  setup do
    @admin = usuarios(:admin)
    @counted = FechamentoDeTurno.create!(user: usuarios(:operator), counted_cash: 18) # esperado: 20
  end

  test "closed shifts with cash are to be deposited until a deposit includes them" do
    empty = FechamentoDeTurno.create!(user: @admin, counted_cash: 0)
    assert_equal [ @counted ], FechamentoDeTurno.to_deposit.to_a
    assert_not_includes FechamentoDeTurno.to_deposit, empty

    deposit = build_deposit(amount: 15)
    assert deposit.register([ @counted.id ])
    assert_empty FechamentoDeTurno.to_deposit
    assert_equal deposit, @counted.reload.bank_deposit
    assert_equal 18, deposit.shifts_cash
    assert_equal(-3, deposit.difference)
  end

  test "uncounted shift uses the expected cash" do
    @counted.update_columns(automatico: true, dinheiro_contado: nil)
    assert_equal [ @counted ], FechamentoDeTurno.to_deposit.to_a
    assert_equal 20, @counted.reload.cash_to_deposit
  end

  test "the same shift does not enter two deposits" do
    first = build_deposit
    assert first.register([ @counted.id ])
    second = build_deposit
    assert_not second.register([ @counted.id ])
    assert second.errors.added?(:base, :already_deposited)
    assert_not second.persisted?
    assert_equal first, @counted.reload.bank_deposit
  end

  test "needs at least one shift and a positive amount" do
    deposit = build_deposit
    assert_not deposit.register([ "" ])
    assert deposit.errors.added?(:base, :no_shift_closings)

    deposit = build_deposit(amount: 0)
    assert_not deposit.register([ @counted.id ])
    assert deposit.errors.of_kind?(:amount, :greater_than)
    assert_nil @counted.reload.bank_deposit
  end

  test "date is neither in the future nor before the closing" do
    deposit = build_deposit(deposited_on: Date.tomorrow)
    assert_not deposit.register([ @counted.id ])
    assert deposit.errors.added?(:deposited_on, :in_future)

    deposit = build_deposit(deposited_on: Date.yesterday)
    assert_not deposit.register([ @counted.id ])
    assert deposit.errors.added?(:deposited_on, :before_closing)
  end

  test "deleting the deposit returns the shifts" do
    deposit = build_deposit
    deposit.register([ @counted.id ])
    deposit.destroy!
    assert_equal [ @counted ], FechamentoDeTurno.to_deposit.to_a
  end

  private
    def build_deposit(**attributes)
      DepositoBancario.new(user: @admin, amount: 18, deposited_on: Date.current, **attributes)
    end
end
