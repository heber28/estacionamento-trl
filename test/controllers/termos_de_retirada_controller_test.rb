require "test_helper"

class TermosDeRetiradaControllerTest < ActionDispatch::IntegrationTest
  setup do
    @operator = usuarios(:operator)
    @attributes = { plate: "abc-1234", year: "2015", renavam_code: "0012345678-9", name: " José  da Silva ",
      address: "Rua das Flores, 10", city: "Londrina", state: "PR", cpf: "529.982.247-25", phone: "(43) 98765-4321",
      driver: "Carlos Lima", document: "RG 1.234.567-8", days_count: "3" }
    sign_in_as @operator
  end

  test "operator registers a term without monthly customer" do
    get new_termo_de_retirada_path
    assert_response :success

    assert_difference("TermoDeRetirada.count") do
      post termos_de_retirada_path, params: { termo_de_retirada: @attributes.merge(monthly_customer_id: "") }
    end
    term = TermoDeRetirada.last
    assert_redirected_to term
    assert_nil term.monthly_customer
    assert_equal @operator, term.user
    assert_equal [ "ABC1234", 2015, "00123456789", "José da Silva", "52998224725", 3 ],
      [ term.plate, term.year, term.renavam_code, term.name, term.cpf, term.days_count ]

    follow_redirect!
    [ "ABC-1234", "529.982.247-25", "Londrina / PR", "Carlos Lima", "RG 1.234.567-8" ].each do |text|
      assert_select ".details dd", text: text
    end
  end

  test "registers a term for a monthly customer" do
    term = create_term(monthly_customer: mensalistas(:maria))
    get termos_de_retirada_path
    assert_select "##{dom_id(term)} td", text: "Maria Souza"
  end

  test "every field but the monthly customer is required" do
    @attributes.each_key do |field|
      assert_no_difference("TermoDeRetirada.count", "sem #{field}") do
        post termos_de_retirada_path, params: { termo_de_retirada: @attributes.merge(field => " ") }
      end
      assert_response :unprocessable_content
    end
  end

  test "rejects invalid values" do
    { plate: "AB12", year: "1800", renavam_code: "123", state: "XX", cpf: "111.111.111-11",
      days_count: "-1", monthly_customer_id: "999999" }.each do |field, value|
      assert_no_difference("TermoDeRetirada.count", "#{field} inválido") do
        post termos_de_retirada_path, params: { termo_de_retirada: @attributes.merge(field => value) }
      end
      assert_response :unprocessable_content
    end
  end

  test "searches by name or plate" do
    jose = create_term
    ana = create_term(name: "Ana Souza", plate: "BRA2E19")

    { "jose sil" => jose, "abc-12" => jose, "bra2e" => ana }.each do |query, term|
      get termos_de_retirada_path(busca: query)
      assert_select "tbody tr", 1
      assert_select "##{dom_id(term)}"
    end
    get termos_de_retirada_path(busca: "ninguém")
    assert_select "tbody", 0
  end

  test "only admins change a term" do
    term = create_term
    get edit_termo_de_retirada_path(term)
    assert_redirected_to root_path
    patch termo_de_retirada_path(term), params: { termo_de_retirada: { days_count: 9 } }
    assert_equal 3, term.reload.days_count

    sign_in_as usuarios(:admin)
    get edit_termo_de_retirada_path(term)
    assert_response :success
    patch termo_de_retirada_path(term), params: { termo_de_retirada: { days_count: 9 } }
    assert_redirected_to term
    assert_equal 9, term.reload.days_count
    assert_equal @operator, term.user
  end

  private
    def create_term(**attributes)
      TermoDeRetirada.create!(**@attributes, user: @operator, **attributes)
    end
end
