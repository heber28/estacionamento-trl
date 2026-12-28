require "test_helper"

class ConveniosControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = usuarios(:admin)
    @agreement = convenios(:acme)
  end

  test "operators cannot manage agreements" do
    sign_in_as(usuarios(:operator))
    get convenios_path
    assert_redirected_to root_path

    assert_no_difference("Convenio.count") do
      post convenios_path, params: { convenio: { company_name: "X", free_minutes: 60 } }
    end
  end

  test "lists agreements" do
    sign_in_as(@admin)
    get convenios_path
    assert_response :success
    assert_select "tbody tr", 2
    assert_select "##{dom_id(@agreement)} td", text: "1h"
  end

  test "creates an agreement" do
    sign_in_as(@admin)
    assert_difference("Convenio.count") do
      post convenios_path, params: { convenio: { company_name: "Padaria Pão Quente", free_minutes: 90 } }
    end
    assert_redirected_to convenios_path
    agreement = Convenio.last
    assert_equal "Padaria Pão Quente", agreement.company_name
    assert_equal 90, agreement.free_minutes
    assert agreement.active?
  end

  test "creates an unlimited agreement" do
    sign_in_as(@admin)
    assert_difference("Convenio.count") do
      post convenios_path, params: { convenio: { company_name: "Hotel Central", unlimited: "1" } }
    end
    agreement = Convenio.last
    assert agreement.unlimited?
    get convenios_path
    assert_select "##{dom_id(agreement)} td", text: "Sem limite"
    get edit_convenio_path(agreement)
    assert_select "input[name='convenio[free_minutes]'][disabled]"
  end

  test "rejects an invalid agreement" do
    sign_in_as(@admin)
    assert_no_difference("Convenio.count") do
      post convenios_path, params: { convenio: { company_name: "", free_minutes: 0 } }
    end
    assert_response :unprocessable_content
  end

  test "updates and deactivates an agreement" do
    sign_in_as(@admin)
    patch convenio_path(@agreement), params: { convenio: { free_minutes: 120, active: "0" } }
    assert_redirected_to convenios_path
    @agreement.reload
    assert_equal 120, @agreement.free_minutes
    assert_not @agreement.active?
  end
end
