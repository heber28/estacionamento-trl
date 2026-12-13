require "test_helper"

class AgreementsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:admin)
    @agreement = agreements(:acme)
  end

  test "operators cannot manage agreements" do
    sign_in_as(users(:operator))
    get agreements_path
    assert_redirected_to root_path

    assert_no_difference("Agreement.count") do
      post agreements_path, params: { agreement: { company_name: "X", free_minutes: 60 } }
    end
  end

  test "lists agreements" do
    sign_in_as(@admin)
    get agreements_path
    assert_response :success
    assert_select "tbody tr", 2
    assert_select "##{dom_id(@agreement)} td", text: "1h"
  end

  test "creates an agreement" do
    sign_in_as(@admin)
    assert_difference("Agreement.count") do
      post agreements_path, params: { agreement: { company_name: "Padaria Pão Quente", free_minutes: 90 } }
    end
    assert_redirected_to agreements_path
    agreement = Agreement.last
    assert_equal "Padaria Pão Quente", agreement.company_name
    assert_equal 90, agreement.free_minutes
    assert agreement.active?
  end

  test "rejects an invalid agreement" do
    sign_in_as(@admin)
    assert_no_difference("Agreement.count") do
      post agreements_path, params: { agreement: { company_name: "", free_minutes: 0 } }
    end
    assert_response :unprocessable_content
  end

  test "updates and deactivates an agreement" do
    sign_in_as(@admin)
    patch agreement_path(@agreement), params: { agreement: { free_minutes: 120, active: "0" } }
    assert_redirected_to agreements_path
    @agreement.reload
    assert_equal 120, @agreement.free_minutes
    assert_not @agreement.active?
  end
end
