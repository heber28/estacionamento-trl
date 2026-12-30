require "test_helper"

class TicketTest < ActiveSupport::TestCase
  test "entry uses the active price table" do
    travel_to Time.zone.local(2026, 12, 12, 10, 0) do
      ticket = Ticket.create!(entry_user: usuarios(:operator))
      assert_equal tabelas_de_preco(:current), ticket.price_table
      assert_equal Time.current, ticket.entered_at
      assert ticket.parked?
    end
  end

  test "entry fails without an active price table" do
    tabelas_de_preco(:current).update!(active: false)
    ticket = Ticket.new(entry_user: usuarios(:operator))
    assert_not ticket.valid?
    assert ticket.errors.of_kind?(:base, :no_active_price_table)
  end

  test "parked tickets keep their price table when another is activated" do
    ticket = tickets(:parked)
    tabelas_de_preco(:alternative).update!(active: true)
    assert_equal tabelas_de_preco(:current), ticket.reload.price_table
  end

  test "number is zero-padded id plus check digit" do
    ticket = Ticket.new(id: 142)
    assert_equal "000142-8", ticket.number
  end

  test "finds by number in any accepted format" do
    ticket = tickets(:parked)
    check = DigitoVerificador.compute(ticket.id)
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
    last = Ticket.create!(entry_user: usuarios(:operator))
    last.destroy!
    assert_operator Ticket.create!(entry_user: usuarios(:operator)).id, :>, last.id
  end

  test "check out charges according to the price table" do
    ticket = tickets(:parked) # tolerância 15, R$10 1ª hora, R$5/h
    exit_time = ticket.entered_at + 2.hours + 1.minute

    assert ticket.check_out(at: exit_time, payments: { "cash" => 20 }, user: usuarios(:operator))
    ticket.reload
    assert ticket.checked_out?
    assert_equal exit_time.to_i, ticket.exited_at.to_i
    assert_equal BigDecimal("20"), ticket.amount_due
    assert_equal BigDecimal("20"), ticket.amount
    assert_equal [ [ "cash", BigDecimal("20") ] ], ticket.payments.map { |p| [ p.payment_method, p.amount ] }
  end

  test "check out within tolerance is free" do
    ticket = tickets(:parked_recent)
    assert ticket.check_out(at: ticket.entered_at + 10.minutes, user: usuarios(:operator))
    assert_equal 0, ticket.reload.amount
    assert_empty ticket.payments
  end

  test "check out without payments needs a discount reason" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payments: {}, user: usuarios(:operator))
    assert ticket.errors.of_kind?(:discount_reason, :blank)
  end

  test "check out rejects invalid payment method" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payments: { "bitcoin" => 15 }, user: usuarios(:operator))
    assert_includes ticket.errors[:base], "Forma de pagamento: Forma de pagamento não está incluído na lista"
    assert tickets(:parked).reload.parked?
  end

  test "check out cannot happen twice" do
    ticket = tickets(:finished)
    assert_not ticket.check_out(at: Time.current, payments: { "cash" => 15 }, user: usuarios(:operator))
    assert_equal BigDecimal("15"), ticket.reload.amount
    assert_equal 1, ticket.payments.count
  end

  test "entry without login has no operator" do
    ticket = Ticket.create!
    assert_nil ticket.entry_user
  end

  test "check out records the operator" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payments: { "cash" => 15 }, user: usuarios(:admin))
    assert_equal usuarios(:admin), ticket.reload.exit_user
  end

  test "check out requires the operator" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payments: { "cash" => 15 }, user: nil)
    assert ticket.errors.of_kind?(:exit_user, :blank)
  end

  test "full payment in one method" do
    ticket = tickets(:parked) # 90 min → R$ 15
    assert ticket.check_out(at: Time.current, payments: { "pix" => BigDecimal("15") }, user: usuarios(:operator))
    ticket.reload
    assert_equal BigDecimal("15"), ticket.amount_due
    assert_equal BigDecimal("15"), ticket.amount
    assert_not ticket.discounted?
    assert_nil ticket.discount_reason
  end

  test "payment split between methods" do
    ticket = tickets(:parked) # R$ 15
    assert ticket.check_out(at: Time.current, user: usuarios(:operator),
                            payments: { "cash" => BigDecimal("10"), "pix" => BigDecimal("5"), "debit" => nil, "credit" => 0 })
    ticket.reload
    assert_equal BigDecimal("15"), ticket.amount
    assert_not ticket.discounted?
    assert_equal({ "cash" => BigDecimal("10"), "pix" => BigDecimal("5") },
                 ticket.payments.to_h { |p| [ p.payment_method, p.amount ] })
  end

  test "split payments above due are rejected" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, user: usuarios(:operator),
                                payments: { "cash" => BigDecimal("10"), "credit" => BigDecimal("10") })
    assert ticket.errors.of_kind?(:amount, :above_due)
    assert_equal 0, Pagamento.where(ticket: ticket).count
  end

  test "split payments below due need a reason" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, user: usuarios(:operator),
                                payments: { "cash" => BigDecimal("5"), "pix" => BigDecimal("5") })
    assert ticket.errors.of_kind?(:discount_reason, :blank)
  end

  test "records cash tendered and change" do
    ticket = tickets(:parked) # R$ 15
    assert ticket.check_out(at: Time.current, user: usuarios(:operator),
                            payments: { "cash" => BigDecimal("15") }, cash_tendered: BigDecimal("50"))
    cash = ticket.reload.payments.first
    assert_equal BigDecimal("50"), cash.tendered
    assert_equal BigDecimal("35"), cash.change_due
    assert_equal BigDecimal("15"), ticket.amount
  end

  test "cash tendered with a split payment" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, user: usuarios(:operator), cash_tendered: BigDecimal("20"),
                            payments: { "cash" => BigDecimal("5"), "pix" => BigDecimal("10") })
    payments = ticket.reload.payments.index_by(&:payment_method)
    assert_equal BigDecimal("15"), payments["cash"].change_due
    assert_nil payments["pix"].tendered
  end

  test "cash tendered cannot be less than the cash amount" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, user: usuarios(:operator),
                                payments: { "cash" => BigDecimal("15") }, cash_tendered: BigDecimal("10"))
    assert_includes ticket.errors[:base], "Dinheiro: Valor entregue não pode ser menor que o valor recebido em dinheiro"
  end

  test "cash tendered requires a cash payment" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, user: usuarios(:operator),
                                payments: { "pix" => BigDecimal("15") }, cash_tendered: BigDecimal("20"))
    assert ticket.errors.of_kind?(:base, :tendered_without_cash)
  end

  test "only cash payments have tendered" do
    payment = Pagamento.new(ticket: tickets(:finished), payment_method: "pix", amount: 15, tendered: 20)
    assert_not payment.valid?
    assert payment.errors.of_kind?(:tendered, :present)
  end

  test "paying less requires a reason" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payments: { "cash" => BigDecimal("12") }, user: usuarios(:operator))
    assert ticket.errors.of_kind?(:discount_reason, :blank)
  end

  test "paying less with a reason records the discount" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payments: { "cash" => BigDecimal("12") }, user: usuarios(:operator),
                            discount_reason: "  Cliente sem troco ")
    ticket.reload
    assert_equal BigDecimal("15"), ticket.amount_due
    assert_equal BigDecimal("12"), ticket.amount
    assert_equal BigDecimal("3"), ticket.discount
    assert_equal "Cliente sem troco", ticket.discount_reason
    assert_includes Ticket.discounted, ticket
  end

  test "cannot pay more than due" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payments: { "cash" => BigDecimal("16") }, user: usuarios(:operator))
    assert ticket.errors.of_kind?(:amount, :above_due)
  end

  test "cannot pay a negative amount" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payments: { "cash" => BigDecimal("-1") }, user: usuarios(:operator),
                                discount_reason: "x")
    assert_includes ticket.errors[:base], "Dinheiro: Valor deve ser maior que 0"
  end

  test "full waiver needs a reason but no payment" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payments: {}, user: usuarios(:operator), discount_reason: "Cortesia")
    ticket.reload
    assert_equal 0, ticket.amount
    assert_empty ticket.payments
  end

  test "reason is dropped when paying in full" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payments: { "pix" => BigDecimal("15") }, user: usuarios(:operator),
                            discount_reason: "sem motivo")
    assert_nil ticket.reload.discount_reason
  end

  test "agreement free time is subtracted before pricing" do
    ticket = tickets(:parked) # 90 min; tabela: 10 até 1h, +5 por hora, tolerância 15 min
    assert ticket.check_out(at: Time.current, payments: { "cash" => 10 }, user: usuarios(:operator),
                            agreement: convenios(:acme)) # 1h abonada → 30 min cobrados
    ticket.reload
    assert_equal convenios(:acme), ticket.agreement
    assert_equal 60, ticket.agreement_free_minutes
    assert_equal BigDecimal("10"), ticket.amount_due
    assert_equal BigDecimal("10"), ticket.amount
    assert_not ticket.discounted?
  end

  test "tolerance applies to the time left after the agreement" do
    ticket = Ticket.create!(entry_user: usuarios(:operator), entered_at: 70.minutes.ago)
    assert ticket.check_out(at: Time.current, user: usuarios(:operator),
                            agreement: convenios(:acme)) # sobram 10 min, dentro da tolerância
    assert_equal 0, ticket.reload.amount_due
  end

  test "agreement covering the whole stay is free" do
    ticket = tickets(:parked)
    agreement = Convenio.create!(company_name: "Generosa", free_minutes: 180)
    assert ticket.check_out(at: Time.current, user: usuarios(:operator), agreement: agreement)
    assert_equal 0, ticket.reload.amount
    assert_empty ticket.payments
  end

  test "unlimited agreement covers any stay" do
    tabelas_de_preco(:current).update!(tolerance_minutes: 0)
    ticket = Ticket.create!(entry_user: usuarios(:operator), entered_at: 5.days.ago)
    agreement = Convenio.create!(company_name: "Hotel Central", unlimited: true)
    assert_operator ticket.amount_at, :>, 0
    assert ticket.check_out(at: Time.current, user: usuarios(:operator), agreement: agreement)

    agreement.update!(unlimited: false, free_minutes: 60) # não altera quem já saiu
    ticket = Ticket.find(ticket.id)
    assert ticket.agreement_unlimited?
    assert_equal 0, ticket.billable_minutes
    assert_equal 0, ticket.amount_due
    assert_empty ticket.payments
  end

  test "keeps the free time even if the agreement changes later" do
    ticket = tickets(:parked)
    ticket.check_out(at: Time.current, payments: { "cash" => 10 }, user: usuarios(:operator), agreement: convenios(:acme))
    convenios(:acme).update!(free_minutes: 120)
    assert_equal 60, ticket.reload.agreement_free_minutes
    assert_equal BigDecimal("10"), ticket.amount_due
  end

  test "agreement value is 30% of the normal price of the free time" do
    entered_at = 10.hours.ago
    { 10 => "0", 30 => "3", 60 => "3", 200 => "3" }.each do |minutes, value| # abona até 1h; 10 min está na tolerância
      ticket = Ticket.create!(entry_user: usuarios(:operator), entered_at: entered_at)
      at = entered_at + minutes.minutes
      due = ticket.amount_at(at, agreement: convenios(:acme))
      assert ticket.check_out(at: at, payments: { "cash" => due }, user: usuarios(:operator), agreement: convenios(:acme))
      assert_equal BigDecimal(value), ticket.reload.agreement_value, "#{minutes} min"
    end
  end

  test "agreement value is stored on exit and survives price changes" do
    ticket = tickets(:parked)
    assert_nil ticket.agreement_value
    assert ticket.check_out(at: Time.current, payments: { "cash" => 10 }, user: usuarios(:operator), agreement: convenios(:acme))
    ticket.price_table.update!(first_period_price: 50)
    assert_equal BigDecimal("3"), Ticket.find(ticket.id).agreement_value
  end

  test "exit without agreement stores no agreement value" do
    ticket = tickets(:parked)
    assert ticket.check_out(at: Time.current, payments: { "cash" => 15 }, user: usuarios(:operator))
    assert_nil ticket.reload.agreement_value
  end

  test "inactive agreement is rejected" do
    ticket = tickets(:parked)
    assert_not ticket.check_out(at: Time.current, payments: { "cash" => 15 }, user: usuarios(:operator),
                                agreement: convenios(:inactive))
    assert ticket.errors.of_kind?(:agreement, :inactive)
  end
end
