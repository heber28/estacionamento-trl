# Valores como as telas mostram (number_to_currency), para que os testes não
# dependam do símbolo da moeda configurado no locale (com ou sem "R$").
module MoneyTestHelper
  # money(15) → "R$ 15,00" ou "15,00"
  def money(value)
    ActiveSupport::NumberHelper.number_to_currency(value).strip
  end

  # Regex para um texto com valores no meio, tolerando o espaço que sobra
  # quando o símbolo é vazio: money_text("Falta de %s", 2.5)
  def money_text(template, *values)
    parts = template.split("%s", -1).map { |part| Regexp.escape(part).gsub("\\ ", "\\s+") }
    Regexp.new(parts.each_with_index.map { |part, i| i < values.size ? part + "\\s*" + Regexp.escape(money(values[i])) : part }.join)
  end
end

ActiveSupport.on_load(:active_support_test_case) do
  include MoneyTestHelper
end
