require "test_helper"

class ProductTest < ActiveSupport::TestCase
  test "valid product with normalized name" do
    product = Product.new(name: "  Chaveiro   do estacionamento ", price: 10)
    assert product.valid?
    assert_equal "Chaveiro do estacionamento", product.name
  end

  test "requires a unique name and a positive price" do
    assert_not Product.new(name: " ", price: 1).valid?
    assert_not Product.new(name: "Novo", price: 0).valid?
    duplicate = Product.new(name: "ÁGUA MINERAL", price: 1)
    assert_not duplicate.valid?
    assert duplicate.errors.of_kind?(:name, :taken)
  end
end
