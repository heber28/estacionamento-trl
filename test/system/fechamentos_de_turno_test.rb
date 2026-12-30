require "application_system_test_case"

class FechamentosDeTurnoTest < ApplicationSystemTestCase
  test "operator closes the shift" do
    sign_in_as usuarios(:operator)
    visit root_path
    within(".user-menu") { click_on "Fechar turno" }

    assert_selector "h1", text: "Fechar turno"
    assert_selector ".shift-expected-cash", text: money(20)
    fill_in "Dinheiro em caixa (sem o fundo de troco)", with: "21,00"
    fill_in "Observações", with: "Cliente deixou o troco"
    take_screenshot

    accept_confirm { click_on "Fechar turno", class: "btn-primary" }
    assert_text "Turno fechado. Você saiu do sistema."
    assert_selector ".cash-difference-text", text: money_text("Sobra de %s", 1)
    assert_no_link "Pátio"
    take_screenshot

    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "print")
    assert_selector ".shift-receipt", visible: true
    assert_no_selector ".auth-brand", visible: true
    # A moldura da tela de login não pode apertar o papel de 80 mm
    assert_equal "0px", page.evaluate_script("getComputedStyle(document.querySelector('.auth-box')).paddingLeft")
    take_screenshot
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "")

    click_on "Entrar"
    assert_field "Usuário"
  end

  test "admin menu stays on one line" do
    sign_in_as usuarios(:admin)
    visit fechamentos_de_turno_path
    assert_operator page.evaluate_script("document.querySelector('.topbar').offsetHeight"), :<=, 60
    take_screenshot
  end

  test "admin picks the operator and closes the shift" do
    sign_in_as usuarios(:admin)
    visit new_fechamento_de_turno_path
    select "Otávio Operador", from: "Operador do turno"
    assert_selector ".shift-operator", text: "Otávio Operador"
    fill_in "Dinheiro em caixa (sem o fundo de troco)", with: "20"
    take_screenshot

    accept_confirm("Fechar o turno de Otávio Operador agora? Depois de fechado, não dá para alterar a contagem.") do
      click_on "Fechar turno", class: "btn-primary"
    end
    assert_text "Turno de Otávio Operador fechado."
    assert_text "Fechado por Ana Admin."
  end

  test "printed closing fits 80 mm paper" do
    sign_in_as usuarios(:admin)
    closing = FechamentoDeTurno.create!(user: usuarios(:operator), closed_by: usuarios(:admin), counted_cash: 17.5,
      notes: "Observação comprida para conferir que o texto quebra dentro da largura do papel térmico")
    visit fechamento_de_turno_path(closing)

    # Mídia de impressão numa janela da largura do papel (80 mm ≈ 302 px)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "print")
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 302, height: 800,
      deviceScaleFactor: 1, mobile: false)
    assert_selector ".shift-receipt", visible: true
    assert_no_selector ".shift-totals", visible: true
    widths = page.evaluate_script(<<~JS)
      [document.querySelector(".shift-receipt").getBoundingClientRect().width,
       document.documentElement.scrollWidth]
    JS
    assert_operator widths[0], :<=, 273 # 72 mm úteis
    assert_operator widths[1], :<=, 302 # nada passa da largura do papel
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "")
  end
end
