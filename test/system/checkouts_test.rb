require "application_system_test_case"

class CheckoutsTest < ApplicationSystemTestCase
  setup do
    sign_in_as users(:operator)
    @ticket = tickets(:parked) # R$ 15,00
  end

  test "paying the whole amount in one method" do
    visit new_ticket_checkout_path(@ticket)
    assert_text "Falta receber R$ 15,00"
    assert_no_field "Motivo do desconto"

    find_field("Pix").click
    assert_field "Pix", with: "15,00"
    assert_text "Total recebido: R$ 15,00"

    click_on "Confirmar saída"
    assert_text "Saída do ticket #{@ticket.number} registrada"
    assert_equal({ "pix" => BigDecimal("15") }, @ticket.reload.payments.to_h { |p| [ p.payment_method, p.amount ] })
  end

  test "splitting between cash and card" do
    visit new_ticket_checkout_path(@ticket)

    fill_in "Dinheiro", with: "10"
    assert_text "Recebido R$ 10,00. Falta R$ 5,00"
    find_field("Cartão de débito").click
    assert_field "Cartão de débito", with: "5,00"
    assert_text "Total recebido: R$ 15,00"
    assert_no_field "Motivo do desconto"
    take_screenshot

    click_on "Confirmar saída"
    assert_text "Saída do ticket #{@ticket.number} registrada"
    assert_selector ".payment-list li", text: money_text("Dinheiro: %s", 10)
    assert_selector ".payment-list li", text: money_text("Cartão de débito: %s", 5)
  end

  test "cash tendered fills the cash amount and shows the change" do
    visit new_ticket_checkout_path(@ticket)

    fill_in "Valor entregue pelo cliente", with: "50"
    assert_field "Dinheiro", with: "15,00"
    assert_selector ".change-due", text: "Troco: R$ 35,00"
    assert_text "Total recebido: R$ 15,00"
    scroll_to find(".payment-split"), align: :center
    take_screenshot

    click_on "Confirmar saída"
    assert_text "Saída do ticket #{@ticket.number} registrada"
    assert_text money_text("Dinheiro (entregue %s, troco %s)", 50, 35)
  end

  test "cash tendered less than due leaves the rest for another method" do
    visit new_ticket_checkout_path(@ticket)

    fill_in "Valor entregue pelo cliente", with: "10"
    assert_field "Dinheiro", with: "10,00"
    assert_selector ".change-due", text: "Troco: R$ 0,00"
    find_field("Pix").click
    assert_field "Pix", with: "5,00"
    assert_text "Total recebido: R$ 15,00"
  end

  test "cash follows the other methods when it came from the tendered amount" do
    visit new_ticket_checkout_path(@ticket)

    fill_in "Valor entregue pelo cliente", with: "20"
    assert_field "Dinheiro", with: "15,00"
    fill_in "Cartão de crédito", with: "10"
    assert_field "Dinheiro", with: "5,00"
    assert_selector ".change-due", text: "Troco: R$ 15,00"
  end

  test "receiving less than due asks for a reason" do
    visit new_ticket_checkout_path(@ticket)

    fill_in "Dinheiro", with: "12"
    assert_text "Falta R$ 3,00: será registrado como desconto"
    fill_in "Motivo do desconto", with: "Cliente sem troco"
    click_on "Confirmar saída"

    assert_text "Saída do ticket #{@ticket.number} registrada"
    assert_equal BigDecimal("3"), @ticket.reload.discount
  end

  test "warns when the total passes the amount due" do
    visit new_ticket_checkout_path(@ticket)

    fill_in "Dinheiro", with: "10"
    fill_in "Pix", with: "10"
    assert_text "passa R$ 5,00 do valor devido"
  end
end
