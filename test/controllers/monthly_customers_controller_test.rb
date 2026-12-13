require "test_helper"

class MonthlyCustomersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:admin)
    @customer = monthly_customers(:maria)
  end

  def valid_params(**attrs)
    { monthly_customer: {
      name: "Carlos Pereira", cpf: "111.444.777-35", phone: "(11) 91234-5678",
      monthly_fee: "320.00", due_day: 20,
      vehicles_attributes: { "0" => { plate: "qwe-1234", description: "Fiat Uno" }, "1" => { plate: "", description: "" } }
    }.merge(attrs) }
  end

  test "operators cannot manage monthly customers" do
    sign_in_as(users(:operator))
    get monthly_customers_path
    assert_redirected_to root_path

    assert_no_difference("MonthlyCustomer.count") do
      post monthly_customers_path, params: valid_params
    end
  end

  test "lists monthly customers with their plates" do
    sign_in_as(@admin)
    get monthly_customers_path
    assert_response :success
    assert_select "tbody tr", 2
    assert_select "##{dom_id(@customer)} .plates", text: /ABC-1234.*BRA2E19/m
  end

  test "new form has a blank vehicle row" do
    sign_in_as(@admin)
    get new_monthly_customer_path
    assert_response :success
    assert_select "input[name='monthly_customer[vehicles_attributes][0][plate]']"
  end

  test "creates a monthly customer with a vehicle, ignoring blank vehicle rows" do
    sign_in_as(@admin)
    assert_difference([ "MonthlyCustomer.count", "MonthlyVehicle.count" ], 1) do
      post monthly_customers_path, params: valid_params
    end
    assert_redirected_to monthly_customers_path
    customer = MonthlyCustomer.last
    assert_equal "Carlos Pereira", customer.name
    assert_equal "11144477735", customer.cpf
    assert_equal BigDecimal("320"), customer.monthly_fee
    assert_equal 20, customer.due_day
    assert customer.active?
    assert_equal [ "QWE1234" ], customer.vehicles.map(&:plate)
  end

  test "rejects an invalid monthly customer and keeps a vehicle row" do
    sign_in_as(@admin)
    assert_no_difference("MonthlyCustomer.count") do
      post monthly_customers_path, params: valid_params(name: "", vehicles_attributes: {})
    end
    assert_response :unprocessable_content
    assert_select "input[name='monthly_customer[vehicles_attributes][0][plate]']"
  end

  test "rejects a plate already used by another customer" do
    sign_in_as(@admin)
    assert_no_difference("MonthlyCustomer.count") do
      post monthly_customers_path, params: valid_params(vehicles_attributes: { "0" => { plate: "XYZ-9876" } })
    end
    assert_response :unprocessable_content
  end

  test "edit form shows existing vehicles plus a blank row" do
    sign_in_as(@admin)
    get edit_monthly_customer_path(@customer)
    assert_response :success
    assert_select "input[name$='[plate]']", 3
    assert_select "input[name$='[_destroy]'][type=checkbox]", 2
  end

  test "updates, adds and removes vehicles and deactivates" do
    sign_in_as(@admin)
    patch monthly_customer_path(@customer), params: { monthly_customer: {
      monthly_fee: "400", active: "0",
      vehicles_attributes: {
        "0" => { id: monthly_vehicles(:maria_gol).id, _destroy: "1" },
        "1" => { id: monthly_vehicles(:maria_onix).id, description: "Onix preto" },
        "2" => { plate: "HJK3L45", description: "Moto" }
      }
    } }
    assert_redirected_to monthly_customers_path
    @customer.reload
    assert_equal BigDecimal("400"), @customer.monthly_fee
    assert_not @customer.active?
    assert_equal [ "BRA2E19", "HJK3L45" ], @customer.vehicles.map(&:plate)
    assert_equal "Onix preto", @customer.vehicles.first.description
  end
end
