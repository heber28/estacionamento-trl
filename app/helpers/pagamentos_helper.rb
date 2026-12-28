module PagamentosHelper
  # "Dinheiro: R$ 15,00 (entregue R$ 50,00, troco R$ 35,00)"
  def payment_description(payment, with_amount: true)
    text = payment.human_payment_method
    text += ": #{number_to_currency payment.amount}" if with_amount
    if payment.tendered
      text += " (entregue #{number_to_currency payment.tendered}, troco #{number_to_currency payment.change_due})"
    end
    text
  end
end
