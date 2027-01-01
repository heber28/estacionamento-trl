require "application_system_test_case"

class DepositosBancariosTest < ApplicationSystemTestCase
  test "admin registers a deposit" do
    FechamentoDeTurno.create!(user: usuarios(:operator), counted_cash: 20)
    FechamentoDeTurno.create!(user: usuarios(:admin), counted_cash: 1230.5)
    sign_in_as usuarios(:admin)
    visit root_path
    click_on "Depósitos"

    find("input[aria-label='Marcar todos os turnos']").check
    assert_selector "[data-deposit-target=total]", text: "1.250,50"
    fill_in "Valor depositado", with: "1.250,00"
    assert_text "0,50 a menos que o dinheiro dos turnos marcados."
    fill_in "Valor depositado", with: "1.250,50"
    assert_no_text "a menos que o dinheiro"
    take_screenshot

    click_on "Registrar depósito"
    assert_text(/Depósito de .*1\.250,50 registrado/)
    take_screenshot
    accept_confirm { click_on "Excluir" }
    assert_text(/excluído. Os turnos voltaram/)
    assert_operator page.evaluate_script("document.querySelector('.topbar').offsetHeight"), :<=, 60
  end
end
