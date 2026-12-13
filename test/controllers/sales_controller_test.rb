require "test_helper"

class SalesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:operator)
    @water = products(:water)
    @coffee = products(:coffee)
  end

  test "sale screen lists only active products" do
    get new_sale_path
    assert_response :success
    assert_select ".sale-product", 2
    assert_select "input[name='quantities[#{@water.id}]']"
    assert_select "input[name='quantities[#{products(:old_candy).id}]']", 0
    assert_select "input[type=radio][name=payment_method]", 4
    assert_select "a", text: "Produtos", count: 0 # só administradores
  end

  test "sale screen without active products" do
    Product.update_all(active: false)
    get new_sale_path
    assert_select ".empty", text: /Nenhum produto ativo/
    assert_select "form[action=?]", sales_path, 0
  end

  test "registers a sale" do
    assert_difference("Sale.count" => 1, "SaleItem.count" => 2) do
      post sales_path, params: { quantities: { @water.id => "2", @coffee.id => "1" }, payment_method: "pix" }
    end
    assert_redirected_to new_sale_path
    assert_equal "Venda de R$ 11,50 registrada.", flash[:notice]
    sale = Sale.last
    assert_equal users(:operator), sale.user
    assert sale.pix?

    follow_redirect!
    assert_select "##{dom_id(sale)}", text: /2× Água mineral, 1× Café/
  end

  test "registers a cash sale with change" do
    post sales_path, params: { quantities: { @water.id => "1" }, payment_method: "cash", tendered: "10,00" }
    assert_equal "Venda de R$ 4,00 registrada. Troco: R$ 6,00.", flash[:notice]
    assert_equal BigDecimal("10"), Sale.last.tendered
  end

  test "tendered is ignored for other payment methods" do
    post sales_path, params: { quantities: { @water.id => "1" }, payment_method: "debit", tendered: "10" }
    assert_redirected_to new_sale_path
    assert_nil Sale.last.tendered
  end

  test "rejects a sale without products and keeps the choices" do
    assert_no_difference("Sale.count") do
      post sales_path, params: { quantities: { @water.id => "0" }, payment_method: "pix" }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Informe a quantidade de pelo menos um produto/
    assert_select "input[name=payment_method][value=pix][checked]"
  end

  test "rejects invalid tendered and insufficient cash" do
    post sales_path, params: { quantities: { @water.id => "1" }, payment_method: "cash", tendered: "abc" }
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Valor entregue não é um número/
    assert_select "input[name='quantities[#{@water.id}]'][value='1']"

    post sales_path, params: { quantities: { @water.id => "2" }, payment_method: "cash", tendered: "5" }
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /não pode ser menor que o total/
  end

  test "operators cannot cancel sales" do
    assert_no_difference("Sale.count") do
      delete sale_path(sales(:yesterday))
    end
    assert_redirected_to root_path
  end

  test "admin cancels a sale" do
    sign_in_as users(:admin)
    sale = sales(:yesterday)
    assert_difference([ "Sale.count", "SaleItem.count" ], -1) do
      delete sale_path(sale)
    end
    assert_redirected_to history_tickets_path(date: sale.sold_at.to_date)
    assert_equal "Venda de R$ 8,00 cancelada.", flash[:notice]
  end
end
