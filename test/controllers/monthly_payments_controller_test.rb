require "test_helper"

class MonthlyPaymentsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @customer = monthly_customers(:maria) # pago até o mês atual
    sign_in_as users(:operator)
  end

  test "shows the payments and the next month to receive" do
    get monthly_customer_payments_path(@customer)
    assert_response :success
    assert_select "h2", text: /Receber mensalidade de #{I18n.l(1.month.from_now.to_date, format: :month_year)}/
    assert_select "input[name='monthly_payment[amount]'][value=?]", "350.00"
    assert_select "tbody tr", 3
    assert_select "button", text: "Estornar", count: 0 # operador não estorna
  end

  test "operator receives the next month" do
    assert_difference("MonthlyPayment.count") do
      post monthly_customer_payments_path(@customer), params: { monthly_payment: { amount: "350", payment_method: "cash" } }
    end
    assert_redirected_to monthly_customer_payments_path(@customer)
    payment = MonthlyPayment.last
    assert_equal 1.month.from_now.to_date.beginning_of_month, payment.reference_month
    assert_equal users(:operator), payment.user
    assert payment.cash?
    assert_match(/Mensalidade de .* de Maria Souza recebida/, flash[:notice])
  end

  test "invalid payment shows errors" do
    assert_no_difference("MonthlyPayment.count") do
      post monthly_customer_payments_path(@customer), params: { monthly_payment: { amount: "0", payment_method: "" } }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error"
  end

  test "operators cannot reverse payments" do
    payment = @customer.payments.last
    assert_no_difference("MonthlyPayment.count") do
      delete monthly_customer_payment_path(@customer, payment)
    end
    assert_redirected_to root_path
  end

  test "admin reverses only the latest payment" do
    sign_in_as users(:admin)
    get monthly_customer_payments_path(@customer)
    assert_select "button", text: "Estornar", count: 1

    first = @customer.payments.first
    assert_no_difference("MonthlyPayment.count") do
      delete monthly_customer_payment_path(@customer, first)
    end
    assert_equal "Só a última mensalidade recebida pode ser estornada.", flash[:alert]

    assert_difference("MonthlyPayment.count", -1) do
      delete monthly_customer_payment_path(@customer, @customer.payments.last)
    end
    assert_redirected_to monthly_customer_payments_path(@customer)
  end
end
