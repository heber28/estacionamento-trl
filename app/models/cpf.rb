# Validação de CPF pelos dígitos verificadores.
module Cpf
  module_function

  # "529.982.247-25" -> "52998224725"
  def normalize(value)
    value.to_s.gsub(/\D/, "")
  end

  def valid?(value)
    digits = normalize(value)
    return false unless digits.match?(/\A\d{11}\z/)
    return false if digits.chars.uniq.size == 1 # 000.000.000-00, 111.111.111-11...

    numbers = digits.chars.map(&:to_i)
    check_digit(numbers.first(9)) == numbers[9] && check_digit(numbers.first(10)) == numbers[10]
  end

  # "52998224725" -> "529.982.247-25"
  def format(value)
    digits = normalize(value)
    digits.match?(/\A\d{11}\z/) ? digits.sub(/\A(\d{3})(\d{3})(\d{3})(\d{2})\z/, '\1.\2.\3-\4') : value
  end

  def check_digit(numbers)
    weight = numbers.size + 1
    sum = numbers.each_with_index.sum { |n, i| n * (weight - i) }
    remainder = sum % 11
    remainder < 2 ? 0 : 11 - remainder
  end
end
