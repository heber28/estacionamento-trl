# Leitura dos campos de pagamento da saída de um ticket (shared/payment_fields).
# Valores ilegíveis viram erros em @ticket.
module PaymentParams
  include MoneyParams

  private
    # Valor recebido em cada forma: { "cash" => 10, "pix" => 5 }. Formas em
    # branco ficam de fora; um valor ilegível vira erro no ticket.
    def payments_from_params
      values = params.fetch(:payments, {}).permit(*Pagamento.payment_methods.keys).to_h
      values.each_with_object({}) do |(method, text), payments|
        value = parse_money(text)
        if value == :invalid
          @ticket.errors.add(:base, :invalid_payment_amount, method: Pagamento.human_payment_method(method))
        elsif value
          payments[method] = value
        end
      end
    end

    def cash_tendered_from_params
      parse_money(params[:cash_tendered]).tap do |value|
        @ticket.errors.add(:base, :invalid_tendered) if value == :invalid
      end
    end
end
