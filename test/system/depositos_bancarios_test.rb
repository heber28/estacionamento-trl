require "application_system_test_case"

class DepositosBancariosTest < ApplicationSystemTestCase
  test "admin registers a deposit" do
    FechamentoDeTurno.create!(user: usuarios(:operator), counted_cash: 20)
    FechamentoDeTurno.create!(user: usuarios(:admin), counted_cash: 230.5)
    sign_in_as usuarios(:admin)
    visit root_path
    click_on "Depósitos"
    click_on "Cadastrar valor inicial"
    fill_in "Valor", with: "1.000,00"
    fill_in "Descrição", with: "Saldo do sistema anterior"
    take_screenshot
    click_on "Salvar"
    assert_text(/Valor inicial de .*1\.000,00 cadastrado/)

    find("input[aria-label='Marcar tudo']").check
    assert_selector "[data-deposit-target=total]", text: "1.250,50"
    fill_in "Valor depositado", with: "1.250,00"
    assert_text "0,50 a menos que o dinheiro marcado."
    fill_in "Valor depositado", with: "1.250,50"
    assert_no_text "a menos que o dinheiro"
    take_screenshot

    click_on "Registrar depósito"
    assert_text(/Depósito de .*1\.250,50 registrado/)
    take_screenshot
    accept_confirm { click_on "Excluir" }
    assert_text(/excluído. O dinheiro voltou/)
    assert_operator page.evaluate_script("document.querySelector('.topbar').offsetHeight"), :<=, 60

    accept_confirm { within(".pending-shifts") { click_on "Excluir" } }
    assert_text(/Valor inicial de .*1\.000,00 excluído/)
  end
end
