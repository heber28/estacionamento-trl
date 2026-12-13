require "test_helper"

class SaleTest < ActiveSupport::TestCase
  setup do
    @water = products(:water)   # R$ 4,00
    @coffee = products(:coffee) # R$ 3,50
  end

  def build(quantities, **attrs)
    Sale.build_from(quantities, user: users(:operator), payment_method: "pix", **attrs)
  end

  test "builds items from quantities and computes the total" do
    sale = build({ @water.id.to_s => "2", @coffee.id.to_s => "1" })
    assert sale.save
    assert_equal BigDecimal("11.5"), sale.total
    assert_equal BigDecimal("4"), sale.items.find { |item| item.product == @water }.unit_price
    assert_in_delta Time.current, sale.sold_at, 1
  end

  test "keeps the price at the time of the sale" do
    sale = build({ @water.id.to_s => "1" })
    sale.save!
    @water.update!(price: 5)
    assert_equal BigDecimal("4"), sale.reload.total
  end

  test "ignores blank and zero quantities, inactive and unknown products" do
    sale = build({ @water.id.to_s => "", @coffee.id.to_s => "0", products(:old_candy).id.to_s => "3", "999" => "1" })
    assert_empty sale.items
    assert_not sale.valid?
    assert sale.errors.of_kind?(:base, :no_items)
    assert_equal 1, sale.errors.count
  end

  test "rejects invalid quantities" do
    [ "-1", "1.5", "abc" ].each do |text|
      sale = build({ @water.id.to_s => text })
      assert_not sale.valid?, text
      assert sale.errors.of_kind?(:base, :invalid_quantity), text
    end
  end

  test "requires a known payment method" do
    assert_not build({ @water.id.to_s => "1" }, payment_method: nil).valid?
    assert_not build({ @water.id.to_s => "1" }, payment_method: "cheque").valid?
  end

  test "cash tendered must cover the total and gives the change" do
    sale = build({ @water.id.to_s => "2" }, payment_method: "cash", tendered: 10)
    assert sale.save
    assert_equal BigDecimal("2"), sale.change_due

    sale = build({ @water.id.to_s => "2" }, payment_method: "cash", tendered: 5)
    assert_not sale.valid?
    assert sale.errors.of_kind?(:tendered, :less_than_total)
  end

  test "tendered only for cash" do
    sale = build({ @water.id.to_s => "1" }, payment_method: "debit", tendered: 10)
    assert_not sale.valid?
    assert sale.errors.of_kind?(:tendered, :present)
  end

  test "products already sold cannot be deleted" do
    assert_not products(:water).destroy
  end
end
