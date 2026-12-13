require "test_helper"

class CpfTest < ActiveSupport::TestCase
  test "accepts valid CPFs with or without punctuation" do
    assert Cpf.valid?("529.982.247-25")
    assert Cpf.valid?("52998224725")
    assert Cpf.valid?("11144477735")
  end

  test "rejects wrong check digits, wrong length and repeated digits" do
    assert_not Cpf.valid?("529.982.247-26")
    assert_not Cpf.valid?("5299822472")
    assert_not Cpf.valid?("111.111.111-11")
    assert_not Cpf.valid?("")
  end

  test "formats" do
    assert_equal "529.982.247-25", Cpf.format("52998224725")
    assert_equal "123", Cpf.format("123")
  end
end
