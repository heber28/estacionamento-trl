module ShiftClosingsHelper
  SOURCE_LABELS = { parking: "Estacionamento", monthly: "Mensalidades", other: "Outros" }.freeze

  # last_closed_at: ShiftClosing.last_closed_at_by_user
  def receipt_closed?(last_closed_at, user_id, time)
    closed_at = last_closed_at[user_id]
    closed_at.present? && time <= closed_at
  end

  def shift_source_label(source)
    SOURCE_LABELS.fetch(source)
  end

  # "Confere", "Sobra de R$ 2,00" ou "Falta de R$ 5,00"
  def cash_difference_label(closing)
    difference = closing.cash_difference
    if difference.zero?
      "Confere"
    elsif difference.positive?
      "Sobra de #{number_to_currency difference}"
    else
      "Falta de #{number_to_currency(-difference)}"
    end
  end

  def cash_difference_class(closing)
    difference = closing.cash_difference
    if difference.zero? then "ok"
    elsif difference.positive? then "warning"
    else "error"
    end
  end

  def shift_period(closing)
    from = closing.opened_at ? l(closing.opened_at, format: :short) : "o início"
    "#{from} a #{l closing.closed_at, format: :short}"
  end
end
