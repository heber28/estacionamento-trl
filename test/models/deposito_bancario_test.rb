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
    assert_equal 18, deposit.included_cash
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
    assert deposit.errors.added?(:base, :no_items)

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

  test "initial amount is deposited together with the shifts" do
    initial = ValorInicial.create!(user: @admin, amount: 500, dated_on: Date.yesterday)
    deposit = build_deposit(amount: 518)
    assert deposit.register([ @counted.id ], [ initial.id ])
    assert_equal 0, deposit.difference
    assert_empty ValorInicial.to_deposit

    again = build_deposit
    assert_not again.register([], [ initial.id ])
    assert again.errors.added?(:base, :already_deposited)

    deposit.destroy!
    assert_equal [ initial ], ValorInicial.to_deposit.to_a
  end

  test "initial amount can be deposited alone but not before its date" do
    initial = ValorInicial.create!(user: @admin, amount: 500, dated_on: Date.current)
    early = build_deposit(deposited_on: Date.yesterday)
    assert_not early.register([], [ initial.id ])
    assert early.errors.added?(:deposited_on, :before_initial_amount)
    assert build_deposit(amount: 500).register([], [ initial.id ])
  end

  private
    def build_deposit(**attributes)
      DepositoBancario.new(user: @admin, amount: 18, deposited_on: Date.current, **attributes)
    end
end
