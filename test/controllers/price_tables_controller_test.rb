require "test_helper"

class PriceTablesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:admin)
    @price_table = price_tables(:current)
  end

  def valid_params(overrides = {})
    {
      name: "Tabela 2027", tolerance_minutes: 15,
      first_period_minutes: 60, first_period_price: "15.00",
      additional_period_minutes: 60, additional_period_price: "7.50",
      daily_price: "60.00", active: "1"
    }.merge(overrides)
  end

  test "should get index" do
    get price_tables_url
    assert_response :success
    assert_select "td", text: "Tabela 2026"
  end

  test "root shows price tables" do
    get root_url
    assert_response :success
  end

  test "should get new" do
    get new_price_table_url
    assert_response :success
  end

  test "should create price_table" do
    assert_difference("PriceTable.count") do
      post price_tables_url, params: { price_table: valid_params }
    end

    created = PriceTable.last
    assert_redirected_to price_table_url(created)
    assert created.active?
    assert_not @price_table.reload.active?
    assert_equal BigDecimal("7.50"), created.additional_period_price
  end

  test "should not create invalid price_table" do
    assert_no_difference("PriceTable.count") do
      post price_tables_url, params: { price_table: valid_params(name: "", first_period_minutes: 0) }
    end

    assert_response :unprocessable_content
    assert_select ".alert-error li", minimum: 2
  end

  test "should show price_table with simulation" do
    get price_table_url(@price_table)
    assert_response :success
    assert_select "td.num", text: "R$ 40,00"
  end

  test "should get edit" do
    get edit_price_table_url(@price_table)
    assert_response :success
  end

  test "should update price_table" do
    patch price_table_url(@price_table), params: { price_table: { first_period_price: "12.00" } }
    assert_redirected_to price_table_url(@price_table)
    assert_equal BigDecimal("12.00"), @price_table.reload.first_period_price
  end

  test "should destroy unused price_table" do
    assert_difference("PriceTable.count", -1) do
      delete price_table_url(price_tables(:old))
    end

    assert_redirected_to price_tables_url
  end

  test "should not destroy price_table used by tickets" do
    assert_no_difference("PriceTable.count") do
      delete price_table_url(@price_table)
    end

    assert_redirected_to price_table_url(@price_table)
  end

  test "operators can view but not change price tables" do
    sign_in_as users(:operator)

    get price_tables_url
    assert_response :success
    assert_select "a", text: "Nova tabela", count: 0

    get price_table_url(@price_table)
    assert_response :success

    get new_price_table_url
    assert_redirected_to root_url

    patch price_table_url(@price_table), params: { price_table: { first_period_price: "0" } }
    assert_redirected_to root_url
    assert_equal BigDecimal("10"), @price_table.reload.first_period_price
  end
end
