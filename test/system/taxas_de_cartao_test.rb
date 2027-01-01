require "application_system_test_case"

class TaxasDeCartaoTest < ApplicationSystemTestCase
  test "admin registers a card rate" do
    sign_in_as usuarios(:admin)
    visit tabelas_de_preco_path
    click_on "Taxas de cartão e Pix"
    within("#taxa_credit") do
      fill_in "Taxa (%)", with: "2,7142"
      fill_in "Prazo para o crédito (dias)", with: "30"
      click_on "Salvar"
    end
    assert_text "Taxa de Cartão de crédito salva."
    within("#taxa_credit") { assert_field "Taxa (%)", with: "2,7142" }
    take_screenshot
  end
end
