require "application_system_test_case"

class LancamentosDeCartaoTest < ApplicationSystemTestCase
  test "admin imports the card entries of a bank statement" do
    TaxaDeCartao.create!(payment_method: "debit", percentage: "1.6054", days_to_credit: 1)
    TaxaDeCartao.create!(payment_method: "credit", percentage: "2.7142", days_to_credit: 30)
    sign_in_as usuarios(:admin)
    visit depositos_bancarios_path
    click_on "Lançamentos de cartão"
    attach_file "Extrato da Caixa (txt)", file_fixture("extrato_caixa.txt")
    click_on "Conferir"
    assert_text "Mastercard"
    take_screenshot
    click_on "Importar 2 lançamentos"
    assert_text "2 lançamentos importados."
    take_screenshot
  end
end
