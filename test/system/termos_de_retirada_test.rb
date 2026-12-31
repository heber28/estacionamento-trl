require "application_system_test_case"

class TermosDeRetiradaTest < ApplicationSystemTestCase
  test "operator registers a withdrawal term" do
    sign_in_as usuarios(:operator)
    click_on "Termos"
    click_on "Novo termo"
    fill_in "Mensalista", with: "souza mar"
    assert_selector "[role=option]", count: 1
    take_screenshot
    find("[role=option]", text: "Maria Souza").click
    assert_field "Mensalista", with: "Maria Souza"
    fill_in "Placa", with: "abc1234"
    fill_in "Ano", with: "2015"
    fill_in "Código Renavam", with: "00123456789"
    fill_in "Diárias", with: "2"
    fill_in "Nome", with: "José da Silva"
    fill_in "CPF", with: "529.982.247-25"
    fill_in "Endereço", with: "Rua das Flores, 10"
    fill_in "Telefone", with: "(43) 98765-4321"
    fill_in "Cidade", with: "Londrina"
    select "PR", from: "UF"
    fill_in "Condutor", with: "Carlos Lima"
    fill_in "Documento", with: "RG 1.234.567-8"
    take_screenshot
    click_on "Salvar"
    assert_text "Termo de retirada de José da Silva cadastrado."
    assert_text "ABC-1234"
    assert_equal mensalistas(:maria), TermoDeRetirada.last.monthly_customer
    take_screenshot
  end

  test "searching the monthly customer with the keyboard" do
    sign_in_as usuarios(:operator)
    visit new_termo_de_retirada_path
    field = find_field("Mensalista")
    chosen = -> { find("select[name='termo_de_retirada[monthly_customer_id]']", visible: :all).value }

    field.send_keys "JOAO", :enter # acha "João Antigo" e não envia o formulário
    assert_field "Mensalista", with: "João Antigo"
    assert_equal mensalistas(:former).id.to_s, chosen.call

    field.send_keys [ :control, "a" ], "zzz"
    assert_text "Nenhum resultado"
    field.send_keys :tab # sem escolha: mantém a anterior
    assert_field "Mensalista", with: "João Antigo"

    field.send_keys [ :control, "a" ], :backspace, :tab
    assert_no_selector "[role=option]"
    assert_equal "", chosen.call
    assert_current_path new_termo_de_retirada_path
  end
end
