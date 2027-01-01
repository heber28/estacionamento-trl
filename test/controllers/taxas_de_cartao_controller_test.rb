require "test_helper"

class TaxasDeCartaoControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as usuarios(:admin) }

  test "operators have no access" do
    sign_in_as usuarios(:operator)
    get taxas_de_cartao_path
    assert_redirected_to root_path
    save_rate
    assert_redirected_to root_path
    assert_equal 0, TaxaDeCartao.count
  end

  test "creates and updates the rate of a card" do
    get tabelas_de_preco_path
    assert_select "a[href=?]", taxas_de_cartao_path
    save_rate(percentage: "1,6054%")
    assert_redirected_to taxas_de_cartao_path
    assert_equal [ "debit", BigDecimal("1.6054"), 1 ], TaxaDeCartao.sole.then { |r| [ r.payment_method, r.percentage, r.days_to_credit ] }
    follow_redirect!
    assert_select "#taxa_debit input[value='1,6054']"

    save_rate(percentage: "2", days_to_credit: "2")
    assert_equal 2, TaxaDeCartao.sole.percentage
  end

  test "rejects invalid values and unknown methods" do
    [ { percentage: "" }, { percentage: "abc" }, { percentage: "100" }, { percentage: "1,60541" }, { days_to_credit: "" }, { days_to_credit: "-1" } ].each do |values|
      save_rate(**values)
      assert_response :unprocessable_content, values.inspect
      assert_select "#taxa_debit .alert-error"
    end
    assert_equal 0, TaxaDeCartao.count

    patch taxa_de_cartao_path("cash"), params: { taxa_de_cartao: { percentage: "1", days_to_credit: "1" } }
    assert_response :not_found
  end

  test "checkout stores the values and only the admin sees them" do
    save_rate(percentage: "2")
    ticket = tickets(:parked)
    post ticket_saida_path(ticket), params: { exited_at: Time.current.to_i, payments: { debit: "10" }, discount_reason: "teste" }
    assert_equal BigDecimal("9.8"), ticket.reload.payments.sole.net_amount
    get ticket_path(ticket)
    assert_select ".card-settlement", text: /líquido\s+9,80/

    sign_in_as usuarios(:operator)
    get ticket_path(ticket)
    assert_select ".card-settlement", 0
  end

  private
    def save_rate(**values)
      patch taxa_de_cartao_path("debit"), params: { taxa_de_cartao: { percentage: "1,99", days_to_credit: "1", **values } }
    end
end
