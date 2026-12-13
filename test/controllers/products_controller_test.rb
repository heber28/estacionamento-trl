require "test_helper"

class ProductsControllerTest < ActionDispatch::IntegrationTest
  test "operators cannot manage products" do
    sign_in_as users(:operator)
    get products_path
    assert_redirected_to root_path
    assert_no_difference("Product.count") do
      post products_path, params: { product: { name: "X", price: "1" } }
    end
  end

  test "lists products" do
    sign_in_as users(:admin)
    get products_path
    assert_response :success
    assert_select "tbody tr", 3
    assert_select "##{dom_id(products(:water))} td.num", text: "R$ 4,00"
  end

  test "creates a product" do
    sign_in_as users(:admin)
    assert_difference("Product.count") do
      post products_path, params: { product: { name: "Lavagem simples", price: "30.00" } }
    end
    assert_redirected_to products_path
    product = Product.last
    assert_equal "Lavagem simples", product.name
    assert_equal BigDecimal("30"), product.price
    assert product.active?
  end

  test "rejects an invalid product" do
    sign_in_as users(:admin)
    assert_no_difference("Product.count") do
      post products_path, params: { product: { name: "", price: "0" } }
    end
    assert_response :unprocessable_content
  end

  test "updates price and deactivates" do
    sign_in_as users(:admin)
    patch product_path(products(:water)), params: { product: { price: "4.50", active: "0" } }
    assert_redirected_to products_path
    products(:water).reload
    assert_equal BigDecimal("4.5"), products(:water).price
    assert_not products(:water).active?
  end
end
