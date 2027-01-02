require "test_helper"

class ExtratoDeCartaoTest < ActiveSupport::TestCase
  HEADER = '"Conta";"Data_Mov";"Nr_Doc";"Historico";"Valor";"Deb_Cred"'

  setup do
    TaxaDeCartao.create!(payment_method: "debit", percentage: "1.6054", days_to_credit: 1)
    TaxaDeCartao.create!(payment_method: "credit", percentage: "2.7142", days_to_credit: 30)
  end

  test "reads only card credits and calculates gross and fee" do
    statement = read(row("C PIX QRES", "58.00"), row("AZCX MC CD", "1553.37"), row("AZCX VS CC", "3.89"), row("AZCX EL CD", "98.39"))
    assert statement.valid?
    assert_equal [ %w[ debit MC ], %w[ credit VS ], %w[ debit EL ] ], statement.entries.map { |e| [ e.payment_method, e.brand ] }
    assert_equal [ Date.new(2025, 5, 2) ], statement.entries.map(&:credited_on).uniq
    assert_equal %w[ 1578.71 4.0 100.0 ].map(&:to_d), statement.entries.map(&:gross_amount)
    assert_equal %w[ 25.34 0.11 1.61 ].map(&:to_d), statement.entries.map(&:admin_fee)
  end

  test "skips what was imported, but keeps equal rows of the same statement" do
    first = row("AZCX MC CD", "10.00")
    assert_equal 1, read(first).import!(usuarios(:admin)).size
    assert_empty read(first).import!(usuarios(:admin))
    assert_equal 1, read(first, first).import!(usuarios(:admin)).size
    assert_equal 1, read(first, first, row("AZCX MC CD", "10.00", date: "20250505")).import!(usuarios(:admin)).size
    assert_equal 3, LancamentoDeCartao.count
  end

  test "card content has no account and reads back the same" do
    statement = read(row("C PIX QRES", "58.00"), row("AZCX MC CD", "10.00"), row("AZCX MC CD", "5.00", direction: "D"))
    assert_no_match(/99887766|PIX/, statement.card_content)
    again = ExtratoDeCartao.new(statement.card_content)
    assert_equal statement.entries.map(&:statement_key), again.entries.map(&:statement_key)
    assert_equal statement.unrecognized, again.unrecognized
    assert_equal 1, again.unrecognized.size
  end

  test "accepts byte order mark, Windows line endings and Latin-1" do
    content = [ HEADER, row("TARIFA MÊS", "1.00"), row("AZCX MC CD", "10.00"), "" ].join("\r\n")
    assert_equal 1, ExtratoDeCartao.new("\uFEFF#{content}".b).entries.size
    assert_equal 1, ExtratoDeCartao.new(content.encode("ISO-8859-1").b).entries.size
  end

  test "refuses the whole file when something is wrong" do
    { "" => /formato/, "qualquer coisa" => /formato/, HEADER => /Nenhum lançamento de cartão/,
      "#{HEADER}\n#{row("AZCX MC CD", "1,50")}" => /linha 2/,
      "#{HEADER}\n#{row("AZCX MC CD", "1.50", date: "20251341")}" => /linha 2/,
      "#{HEADER}\n#{row("AZCX MC CD", "1.50")}\n\"99887766\";\"2025" => /linha 3/ }.each do |content, message|
      assert_match message, ExtratoDeCartao.new(content).error, content
    end
  end

  test "requires the card rate" do
    TaxaDeCartao.where(payment_method: "credit").delete_all
    assert read(row("AZCX MC CD", "10.00")).valid?
    assert_match(/taxa de Cartão de crédito/, read(row("AZCX MC CC", "10.00")).error)
  end

  private
    def read(*rows)
      ExtratoDeCartao.new([ HEADER, *rows ].join("\n"))
    end

    def row(history, amount, date: "20250502", direction: "C")
      [ "99887766", date, "006725", history, amount, direction ].map { |value| "\"#{value}\"" }.join(";")
    end
end
