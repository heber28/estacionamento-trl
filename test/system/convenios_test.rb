require "application_system_test_case"

class ConveniosTest < ApplicationSystemTestCase
  test "registering an unlimited agreement" do
    sign_in_as usuarios(:admin)
    visit new_convenio_path
    fill_in "Empresa", with: "Hotel Central"
    assert_field "Tempo abonado (min)", disabled: false
    check "Sem limite de horas"
    assert_field "Tempo abonado (min)", disabled: true
    take_screenshot
    click_on "Salvar"
    assert_text "Sem limite"
    assert Convenio.find_by!(company_name: "Hotel Central").unlimited?
  end
end
