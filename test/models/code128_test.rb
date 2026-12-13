require "test_helper"

class Code128Test < ActiveSupport::TestCase
  test "symbol table follows the Code 128 rules" do
    assert_equal 106, Code128::PATTERNS.size
    assert_equal Code128::PATTERNS.size, Code128::PATTERNS.uniq.size
    Code128::PATTERNS.each_with_index do |pattern, value|
      widths = pattern.chars.map(&:to_i)
      assert_equal 11, widths.sum, "valor #{value} deve ter 11 módulos"
      assert widths.all? { |width| width.between?(1, 4) }, "valor #{value} tem largura inválida"
      # Paridade do Code 128: barras somam número par de módulos, espaços ímpar
      assert widths.values_at(0, 2, 4).sum.even?, "valor #{value} falha na paridade"
    end
    assert_equal "211214", Code128::PATTERNS[Code128::START_B]
    assert_equal "211232", Code128::PATTERNS[Code128::START_C]
  end

  test "even digits use set C from the start" do
    assert_equal [ 105, 12, 34 ], Code128.values("1234")
  end

  test "odd digits start in set B and switch to set C" do
    assert_equal [ 104, 16, 99, 0, 14, 28 ], Code128.values("0001428")
  end

  test "checksum weights each symbol by its position" do
    # 105 + 12×1 + 34×2 = 185; 185 mod 103 = 82
    assert_equal 82, Code128.checksum([ 105, 12, 34 ])
    # 104 + 16×1 + 99×2 + 0×3 + 14×4 + 28×5 = 514; 514 mod 103 = 102
    assert_equal 102, Code128.checksum(Code128.values("0001428"))
  end

  test "modules include checksum and stop" do
    modules = Code128.modules("0001428")
    # 6 símbolos + verificação (11 módulos cada) + parada (13)
    assert_equal 7 * 11 + 13, modules.sum
    assert_equal [ 2, 3, 3, 1, 1, 1, 2 ], modules.last(7)
    assert_equal [ 2, 1, 1, 2, 1, 4 ], modules.first(6) # início B
  end

  test "rejects non-digits" do
    assert_raises(ArgumentError) { Code128.values("12-3") }
  end
end
