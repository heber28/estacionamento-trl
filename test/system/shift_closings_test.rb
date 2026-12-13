require "application_system_test_case"

class ShiftClosingsTest < ApplicationSystemTestCase
  test "operator closes the shift with a blind count" do
    sign_in_as users(:operator)
    visit root_path
    within(".user-menu") { click_on "Fechar turno" }

    assert_selector "h1", text: "Fechar turno"
    assert_no_text "R$ 20,00"
    fill_in "Dinheiro em caixa (sem o fundo de troco)", with: "21,00"
    fill_in "Observações", with: "Cliente deixou o troco"
    take_screenshot

    accept_confirm { click_on "Fechar turno", class: "btn-primary" }
    assert_text "Turno fechado."
    assert_selector ".cash-difference", text: "Sobra de R$ 1,00"
    take_screenshot
  end

  test "admin menu stays on one line" do
    sign_in_as users(:admin)
    visit shift_closings_path
    assert_operator page.evaluate_script("document.querySelector('.topbar').offsetHeight"), :<=, 60
    take_screenshot
  end
end
