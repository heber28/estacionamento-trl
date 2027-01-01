module DepositosBancariosHelper
  # "Confere", "R$ 2,00 a mais" ou "R$ 5,00 a menos" que o dinheiro dos turnos
  def deposit_difference_label(difference)
    return "Confere" if difference.zero?

    "#{number_to_currency difference.abs} #{difference.positive? ? "a mais" : "a menos"}"
  end
end
