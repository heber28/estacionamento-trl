module MoneyParams
  private
    # "15", "15,5", "15,50", "1.234,50", "R$ 15,00" ou "15.50" → BigDecimal.
    # Em branco → nil. Formato inválido → :invalid. `decimals`: máximo de casas.
    def parse_money(value, decimals: 2)
      text = value.to_s.gsub(/R\$|\s/, "")
      return if text.empty?

      text = text.delete(".").tr(",", ".") if text.include?(",")
      return :invalid unless text.match?(/\A\d+(\.\d{1,#{decimals}})?\z/)

      BigDecimal(text)
    end
end
