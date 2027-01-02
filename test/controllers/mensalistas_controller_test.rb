require "test_helper"

class MensalistasControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = usuarios(:admin)
    @customer = mensalistas(:maria)
  end

  def valid_params(**attrs)
    { mensalista: {
      name: "Carlos Pereira", cpf: "111.444.777-35", phone: "(11) 91234-5678",
      monthly_fee: "320.00", due_day: 20,
      vehicles_attributes: { "0" => { plate: "qwe-1234", description: "Fiat Uno" }, "1" => { plate: "", description: "" } }
    }.merge(attrs) }
  end

  test "operators see the list but cannot create or edit monthly customers" do
    sign_in_as(usuarios(:operator))
    get mensalistas_path
    assert_response :success
    assert_select "a", text: "Novo mensalista", count: 0
    assert_select "a", text: "Editar", count: 0
    assert_select "a[href=?]", mensalista_pagamentos_path(@customer)

    get new_mensalista_path
    assert_redirected_to root_path
    get edit_mensalista_path(@customer)
    assert_redirected_to root_path

    assert_no_difference("Mensalista.count") do
      post mensalistas_path, params: valid_params
    end
  end

  test "filters by name ignoring case and accents" do
    sign_in_as(usuarios(:operator))
    get mensalistas_path, params: { nome: "  JOAO  " }
    assert_select "tbody tr", 1
    assert_select "tbody tr td", text: "João Antigo"
    assert_select "input[name=nome][value=?]", "JOAO"

    get mensalistas_path, params: { nome: "mar sou" }
    assert_select "##{dom_id(@customer)}"
    assert_select "tbody tr", 1

    get mensalistas_path, params: { nome: "Ninguém" }
    assert_select "tbody", 0
    assert_select "p", text: /Nenhum mensalista com o nome "Ninguém"/
  end

  test "lists monthly customers with their plates" do
    sign_in_as(@admin)
    get mensalistas_path
    assert_response :success
    assert_select "tbody tr", 2
    assert_select "##{dom_id(@customer)} .plates", text: /ABC-1234.*BRA2E19/m
  end

  test "new form has a blank vehicle row" do
    sign_in_as(@admin)
    get new_mensalista_path
    assert_response :success
    assert_select "input[name='mensalista[vehicles_attributes][0][plate]']"
  end

  test "creates a monthly customer with a vehicle, ignoring blank vehicle rows" do
    sign_in_as(@admin)
    assert_difference([ "Mensalista.count", "VeiculoMensalista.count" ], 1) do
      post mensalistas_path, params: valid_params
    end
    assert_redirected_to mensalistas_path
    customer = Mensalista.last
    assert_equal "Carlos Pereira", customer.name
    assert_equal "11144477735", customer.cpf
    assert_equal BigDecimal("320"), customer.monthly_fee
    assert_equal 20, customer.due_day
    assert customer.active?
    assert_equal [ "QWE1234" ], customer.vehicles.map(&:plate)
  end

  test "rejects an invalid monthly customer and keeps a vehicle row" do
    sign_in_as(@admin)
    assert_no_difference("Mensalista.count") do
      post mensalistas_path, params: valid_params(name: "", vehicles_attributes: {})
    end
    assert_response :unprocessable_content
    assert_select "input[name='mensalista[vehicles_attributes][0][plate]']"
  end

  test "rejects a plate already used by another customer" do
    sign_in_as(@admin)
    assert_no_difference("Mensalista.count") do
      post mensalistas_path, params: valid_params(vehicles_attributes: { "0" => { plate: "XYZ-9876" } })
    end
    assert_response :unprocessable_content
  end

  test "edit form shows existing vehicles plus a blank row" do
    sign_in_as(@admin)
    get edit_mensalista_path(@customer)
    assert_response :success
    assert_select "input[name$='[plate]']", 3
    assert_select "input[name$='[_destroy]'][type=checkbox]", 2
  end

  test "updates, adds and removes vehicles and deactivates" do
    sign_in_as(@admin)
    patch mensalista_path(@customer), params: { mensalista: {
      monthly_fee: "400", active: "0",
      vehicles_attributes: {
        "0" => { id: veiculos_mensalistas(:maria_gol).id, _destroy: "1" },
        "1" => { id: veiculos_mensalistas(:maria_onix).id, description: "Onix preto" },
        "2" => { plate: "HJK3L45", description: "Moto" }
      }
    } }
    assert_redirected_to mensalistas_path
    @customer.reload
    assert_equal BigDecimal("400"), @customer.monthly_fee
    assert_not @customer.active?
    assert_equal [ "BRA2E19", "HJK3L45" ], @customer.vehicles.map(&:plate)
    assert_equal "Onix preto", @customer.vehicles.first.description
  end

  test "creates an exempt customer and shows no payment form" do
    sign_in_as usuarios(:admin)
    post mensalistas_path, params: valid_params(monthly_fee: "", exempt: "1")
    customer = Mensalista.last
    assert customer.exempt?
    get mensalistas_path
    assert_select "#mensalista_#{customer.id} .badge", text: "Isento"
    get mensalista_pagamentos_path(customer)
    assert_response :success
    assert_select ".monthly-payment-card", count: 0
  end

  test "lists payment status and filters overdue customers" do
    late = Mensalista.create!(name: "Pedro Atrasado", monthly_fee: 200, due_day: 1,
      started_on: 2.months.ago.to_date, vehicles_attributes: [ { plate: "LAT1234" } ])
    sign_in_as(@admin)

    get mensalistas_path
    assert_select "##{dom_id(@customer)} .badge", text: "Em dia"
    assert_select "##{dom_id(late)} .badge-danger"
    assert_select ".overdue-link", text: "1 com mensalidade vencida"

    get mensalistas_path(vencidas: 1)
    assert_select "tbody tr", 1
    assert_select "##{dom_id(late)}"
  end

  test "creates with a start date, which is locked after payments" do
    sign_in_as(@admin)
    post mensalistas_path, params: valid_params(started_on: "2026-11-15")
    assert_equal Date.new(2026, 11, 15), Mensalista.last.started_on

    get edit_mensalista_path(@customer)
    assert_select "input[name='mensalista[started_on]'][disabled]"
    patch mensalista_path(@customer), params: { mensalista: { started_on: "2020-01-01" } }
    assert_response :unprocessable_content
  end
end
