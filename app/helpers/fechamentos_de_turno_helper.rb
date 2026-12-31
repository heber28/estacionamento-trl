module FechamentosDeTurnoHelper
  SOURCE_LABELS = { parking: "Estacionamento", monthly: "Mensalidades", other: "Outros" }.freeze

  # last_closed_at: FechamentoDeTurno.last_closed_at_by_user
  def receipt_closed?(last_closed_at, user_id, time)
    closed_at = last_closed_at[user_id]
    closed_at.present? && time <= closed_at
  end

  def shift_source_label(source)
    SOURCE_LABELS.fetch(source)
  end

  def counted_cash_label(closing)
    closing.uncounted? ? "Não contado" : number_to_currency(closing.counted_cash)
  end

  # "Confere", "Sobra de R$ 2,00", "Falta de R$ 5,00" ou "Não contado"
  def cash_difference_label(closing)
    closing.uncounted? ? "Não contado" : money_difference_label(closing.cash_difference)
  end

  def cash_difference_class(closing)
    closing.uncounted? ? "warning" : money_difference_class(closing.cash_difference)
  end

  def money_difference_label(difference)
    if difference.zero?
      "Confere"
    elsif difference.positive?
      "Sobra de #{number_to_currency difference}"
    else
      "Falta de #{number_to_currency(-difference)}"
    end
  end

  def money_difference_class(difference)
    if difference.zero? then "ok"
    elsif difference.positive? then "warning"
    else "error"
    end
  end

  # Dados guardados numa correção, antes ou depois
  def correction_summary(correction, data)
    return "—" if data.nil?

    correction.ticket? ? correction_ticket_summary(data) : correction_receipt_summary(data)
  end

  # "20,00 (Dinheiro 15,00 + Pix 5,00)"
  def correction_ticket_summary(data)
    return "Mensalista" if data["monthly_customer"]

    text = number_to_currency(data["amount"])
    payments = data["payments"].map { |p| "#{Pagamento.human_payment_method(p["method"])} #{number_to_currency p["amount"]}" }
    payments.any? ? "#{text} (#{payments.join(" + ")})" : text
  end

  # "Taxa de banho nº 123, Caminhoneiro: 10,00 (Dinheiro)"
  def correction_receipt_summary(data)
    text = OutroRecebimento.human_receipt_type(data["receipt_type"]) if data["receipt_type"]
    text = [ text, ("nº #{data["document_number"]}" if data["document_number"]) ].compact.join(" ")
    text = [ text.presence, data["description"].presence ].compact.join(", ")
    "#{text.presence || "—"}: #{number_to_currency data["amount"]} (#{Pagamento.human_payment_method(data["payment_method"])})"
  end

  def shift_period(closing)
    from = closing.opened_at ? l(closing.opened_at, format: :short) : "o início"
    "#{from} a #{l closing.closed_at, format: :short}"
  end
end
