require "test_helper"

class TabelasDePrecoControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as usuarios(:admin)
    @price_table = tabelas_de_preco(:current)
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
    get tabelas_de_preco_url
    assert_response :success
    assert_select "td", text: "Tabela 2026"
  end

  test "root shows price tables" do
    get root_url
    assert_response :success
  end

  test "should get new" do
    get new_tabela_de_preco_url
    assert_response :success
  end

  test "should create price_table" do
    assert_difference("TabelaDePreco.count") do
      post tabelas_de_preco_url, params: { tabela_de_preco: valid_params }
    end

    created = TabelaDePreco.last
    assert_redirected_to tabela_de_preco_url(created)
    assert created.active?
    assert_not @price_table.reload.active?
    assert_equal BigDecimal("7.50"), created.additional_period_price
  end

  test "should not create invalid price_table" do
    assert_no_difference("TabelaDePreco.count") do
      post tabelas_de_preco_url, params: { tabela_de_preco: valid_params(name: "", first_period_minutes: 0) }
    end

    assert_response :unprocessable_content
    assert_select ".alert-error li", minimum: 2
  end

  test "should show price_table with simulation" do
    get tabela_de_preco_url(@price_table)
    assert_response :success
    assert_select "td.num", text: money(40)
  end

  test "should get edit" do
    get edit_tabela_de_preco_url(@price_table)
    assert_response :success
  end

  test "should update price_table" do
    patch tabela_de_preco_url(@price_table), params: { tabela_de_preco: { first_period_price: "12.00" } }
    assert_redirected_to tabela_de_preco_url(@price_table)
    assert_equal BigDecimal("12.00"), @price_table.reload.first_period_price
  end

  test "should destroy unused price_table" do
    assert_difference("TabelaDePreco.count", -1) do
      delete tabela_de_preco_url(tabelas_de_preco(:old))
    end

    assert_redirected_to tabelas_de_preco_url
  end

  test "should not destroy price_table used by tickets" do
    assert_no_difference("TabelaDePreco.count") do
      delete tabela_de_preco_url(@price_table)
    end

    assert_redirected_to tabela_de_preco_url(@price_table)
  end

  test "operators can view but not change price tables" do
    sign_in_as usuarios(:operator)

    get tabelas_de_preco_url
    assert_response :success
    assert_select "a", text: "Nova tabela", count: 0

    get tabela_de_preco_url(@price_table)
    assert_response :success

    get new_tabela_de_preco_url
    assert_redirected_to root_url

    patch tabela_de_preco_url(@price_table), params: { tabela_de_preco: { first_period_price: "0" } }
    assert_redirected_to root_url
    assert_equal BigDecimal("10"), @price_table.reload.first_period_price
  end
end
