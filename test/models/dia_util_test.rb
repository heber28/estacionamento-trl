require "test_helper"

class DiaUtilTest < ActiveSupport::TestCase
  test "easter" do
    { 2024 => "2024-03-31", 2025 => "2025-04-20", 2026 => "2026-04-05", 2027 => "2027-03-28", 2038 => "2038-04-25" }.each do |year, date|
      assert_equal Date.iso8601(date), DiaUtil.easter(year)
    end
  end

  test "first business day skips weekends and bank holidays" do
    {
      "2027-01-05" => "2027-01-05", # terça comum
      "2027-01-09" => "2027-01-11", # sábado
      "2027-01-01" => "2027-01-04", # Ano Novo na sexta
      "2027-02-06" => "2027-02-10", # fim de semana e Carnaval
      "2027-03-26" => "2027-03-29", # Sexta-feira Santa
      "2027-05-27" => "2027-05-28", # Corpus Christi
      "2027-06-04" => "2027-06-07", # Sagrado Coração de Jesus (Londrina)
      "2026-06-12" => "2026-06-15", # o mesmo feriado em outro ano
      "2026-06-04" => "2026-06-05", # Corpus Christi de 2026
      "2027-12-10" => "2027-12-13", # aniversário de Londrina
      "2027-11-20" => "2027-11-22"  # Consciência Negra no sábado
    }.each do |date, expected|
      assert_equal Date.iso8601(expected), DiaUtil.on_or_after(Date.iso8601(date)), date
    end
  end
end
