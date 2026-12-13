require "application_system_test_case"

class SalesTest < ApplicationSystemTestCase
  setup do
    sign_in_as users(:operator)
    @water = products(:water)   # R$ 4,00
    @coffee = products(:coffee) # R$ 3,50
  end

  test "total follows the quantities and cash shows the change" do
    visit new_sale_path
    assert_selector "[data-sale-target=total]", text: "R$ 0,00"
    assert_no_field "Valor entregue pelo cliente (dinheiro)"

    click_on "Mais #{@water.name}"
    click_on "Mais #{@water.name}"
    fill_in "quantities_#{@coffee.id}", with: "1"
    assert_selector "[data-sale-target=total]", text: "R$ 11,50"
    click_on "Menos #{@water.name}"
    assert_field "quantities_#{@water.id}", with: "1"
    assert_selector "[data-sale-target=total]", text: "R$ 7,50"

    choose "Dinheiro"
    fill_in "Valor entregue pelo cliente (dinheiro)", with: "20"
    assert_text "Troco: R$ 12,50"
    take_screenshot

    click_on "Registrar venda"
    assert_text "Venda de R$ 7,50 registrada. Troco: R$ 12,50."
    assert_equal BigDecimal("7.5"), Sale.last.total
  end

  test "tendered field is only for cash" do
    visit new_sale_path
    choose "Pix"
    assert_no_field "Valor entregue pelo cliente (dinheiro)"
    choose "Dinheiro"
    assert_field "Valor entregue pelo cliente (dinheiro)"
  end
end
