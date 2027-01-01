# Dias úteis bancários em Londrina: de segunda a sexta, menos os feriados
# nacionais, os municipais e os dias sem expediente bancário (Carnaval e Corpus
# Christi).
module DiaUtil
  NATIONAL_HOLIDAYS = [ [ 1, 1 ], [ 4, 21 ], [ 5, 1 ], [ 9, 7 ], [ 10, 12 ], [ 11, 2 ], [ 11, 15 ], [ 11, 20 ], [ 12, 25 ] ].freeze
  MUNICIPAL_HOLIDAYS = [ [ 12, 10 ] ].freeze # aniversário de Londrina
  FIXED_HOLIDAYS = (NATIONAL_HOLIDAYS + MUNICIPAL_HOLIDAYS).freeze
  # Dias em relação à Páscoa: segunda e terça de Carnaval, Sexta-feira Santa,
  # Corpus Christi e Sagrado Coração de Jesus (municipal; em 2027, 4 de junho)
  EASTER_OFFSETS = [ -48, -47, -2, 60, 68 ].freeze

  module_function

  def business_day?(date)
    !date.on_weekend? && !holiday?(date)
  end

  # A própria data, se for dia útil, ou o primeiro dia útil depois dela
  def on_or_after(date)
    date += 1 until business_day?(date)
    date
  end

  def holiday?(date)
    FIXED_HOLIDAYS.include?([ date.month, date.day ]) ||
      EASTER_OFFSETS.include?((date - easter(date.year)).to_i)
  end

  # Domingo de Páscoa (algoritmo de Meeus/Jones/Butcher)
  def easter(year)
    a = year % 19
    b, c = year.divmod(100)
    d, e = b.divmod(4)
    g = (8 * b + 13) / 25
    h = (19 * a + b - d - g + 15) % 30
    i, k = c.divmod(4)
    l = (32 + 2 * e + 2 * i - h - k) % 7
    m = (a + 11 * h + 22 * l) / 451
    month, day = (h + l - 7 * m + 114).divmod(31)
    Date.new(year, month, day + 1)
  end
end
