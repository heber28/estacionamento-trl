require "test_helper"

class DigitoVerificadorTest < ActiveSupport::TestCase
  test "matches the reference example" do
    assert_equal 4, DigitoVerificador.compute("572")
    assert DigitoVerificador.valid?("5724")
  end

  test "leading zeros do not change the digit" do
    assert_equal DigitoVerificador.compute("142"), DigitoVerificador.compute("000142")
  end

  test "rejects malformed input" do
    assert_not DigitoVerificador.valid?("")
    assert_not DigitoVerificador.valid?("7")
    assert_not DigitoVerificador.valid?("12a4")
  end

  test "detects every single-digit error" do
    1.upto(2000) do |n|
      number = "#{n}#{DigitoVerificador.compute(n)}"
      number.each_char.with_index do |original, i|
        ("0".."9").each do |replacement|
          next if replacement == original

          typo = number.dup.tap { |s| s[i] = replacement }
          assert_not DigitoVerificador.valid?(typo), "#{number} → #{typo}"
        end
      end
    end
  end

  test "detects every adjacent transposition" do
    1.upto(2000) do |n|
      number = "#{n}#{DigitoVerificador.compute(n)}"
      (0...number.size - 1).each do |i|
        next if number[i] == number[i + 1]

        typo = number.dup.tap { |s| s[i], s[i + 1] = s[i + 1], s[i] }
        assert_not DigitoVerificador.valid?(typo), "#{number} → #{typo}"
      end
    end
  end
end
