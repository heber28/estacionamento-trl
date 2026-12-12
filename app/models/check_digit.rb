# Dígito verificador pelo algoritmo de Damm.
#
# Detecta todos os erros de um único dígito e todas as trocas de dois
# dígitos vizinhos (ex.: 142 digitado como 124). Zeros à esquerda não
# alteram o dígito.
module CheckDigit
  TABLE = [
    [ 0, 3, 1, 7, 5, 9, 8, 6, 4, 2 ],
    [ 7, 0, 9, 2, 1, 5, 4, 8, 6, 3 ],
    [ 4, 2, 0, 6, 8, 7, 1, 3, 5, 9 ],
    [ 1, 7, 5, 0, 9, 8, 3, 4, 2, 6 ],
    [ 6, 1, 2, 3, 0, 4, 5, 9, 7, 8 ],
    [ 3, 6, 7, 4, 2, 0, 9, 5, 8, 1 ],
    [ 5, 8, 6, 9, 7, 2, 0, 1, 3, 4 ],
    [ 8, 9, 4, 5, 3, 6, 2, 0, 1, 7 ],
    [ 9, 4, 3, 8, 6, 1, 7, 2, 0, 5 ],
    [ 2, 5, 8, 1, 4, 3, 6, 7, 9, 0 ]
  ].freeze

  module_function

  # "572" -> 4
  def compute(digits)
    digits.to_s.each_char.reduce(0) { |interim, char| TABLE[interim][char.to_i] }
  end

  # "5724" -> true (número seguido do dígito verificador)
  def valid?(digits_with_check)
    digits_with_check.to_s.match?(/\A\d{2,}\z/) && compute(digits_with_check).zero?
  end
end
