require "test_helper"

class TaxaDeCartaoTest < ActiveSupport::TestCase
  setup do
    TaxaDeCartao.create!(payment_method: "debit", percentage: "1.99", days_to_credit: 1)
    TaxaDeCartao.create!(payment_method: "credit", percentage: "3.5", days_to_credit: 30)
    @exit = Time.zone.local(2027, 1, 8, 22, 30) # sexta-feira à noite
    @ticket = Ticket.create!(entry_user: usuarios(:operator), entered_at: @exit - 90.minutes)
    @due = @ticket.amount_at(@exit)
  end

  test "each card payment stores its own fee, net amount and credit date" do
    assert check_out("debit" => 5, "credit" => @due - 7, "cash" => 2)
    debit, credit, cash = %w[debit credit cash].map { |method| payment(method) }

    assert_equal BigDecimal("0.10"), debit.valor_taxa_cartao # 0,0995
    assert_equal BigDecimal("4.90"), debit.valor_liquido
    assert_equal Date.new(2027, 1, 11), debit.data_credito # sábado passa para segunda
    assert_equal credit.amount, credit.card_fee + credit.net_amount
    assert_equal Date.new(2027, 2, 10), credit.credited_on # domingo, 7/2, passa para depois do Carnaval
    assert_equal [ nil, nil, nil ], [ cash.card_fee, cash.net_amount, cash.credited_on ]
  end

  test "fee uses the four decimal places of the rate" do
    assert_equal BigDecimal("2.71"), TaxaDeCartao.new(percentage: "2.7142").fee_for(100)
    assert_equal BigDecimal("27.14"), TaxaDeCartao.new(percentage: "2.7142").fee_for(1000)
    assert_equal BigDecimal("16.05"), TaxaDeCartao.new(percentage: "1.6054").fee_for(1000)
  end

  test "pix is credited on the next business day without a fee" do
    TaxaDeCartao.create!(payment_method: "pix", percentage: 0, days_to_credit: 1)
    assert check_out("pix" => @due)
    pix = payment("pix")
    assert_equal [ 0, @due ], [ pix.card_fee, pix.net_amount ]
    assert_equal Date.new(2027, 1, 11), pix.credited_on # sexta → segunda

    rate = TaxaDeCartao.pix.sole
    assert_equal Date.new(2027, 1, 6), rate.credit_date_for(Date.new(2027, 1, 5)) # terça → quarta
    assert_equal Date.new(2027, 2, 10), rate.credit_date_for(Date.new(2027, 2, 5)) # véspera do Carnaval
  end

  test "later rate changes do not alter payments already made" do
    check_out("debit" => @due)
    fee = payment("debit").card_fee
    TaxaDeCartao.debit.sole.update!(percentage: 10)
    @ticket.reload.update!(updated_at: Time.current)
    assert_equal fee, payment("debit").card_fee
  end

  test "correcting the payment recalculates the card values" do
    check_out("cash" => @due)
    assert @ticket.correct_payments(payments: { "debit" => @due })
    assert_equal (@due * BigDecimal("0.0199")).round(2), payment("debit").card_fee
    assert_equal Date.new(2027, 1, 11), payment("debit").credited_on
  end

  test "checkout works without a registered rate" do
    TaxaDeCartao.delete_all
    assert check_out("credit" => @due)
    assert_nil payment("credit").net_amount
  end

  test "cash has no rate and the others have one each" do
    assert_not TaxaDeCartao.new(payment_method: "cash", percentage: 1, days_to_credit: 1).valid?
    assert_not TaxaDeCartao.new(payment_method: "debit", percentage: 1, days_to_credit: 1).valid?
  end

  private
    def check_out(payments)
      @ticket.check_out(at: @exit, user: usuarios(:operator), payments: payments)
    end

    def payment(method)
      @ticket.reload.payments.find_by!(payment_method: method)
    end
end
