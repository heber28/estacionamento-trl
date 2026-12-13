require "application_system_test_case"

class EntryTest < ApplicationSystemTestCase
  setup { sign_in_as users(:operator) unless name.include?("without_login") }

  test "one button issues a common ticket when the code is blank" do
    visit new_ticket_path
    take_screenshot
    assert_difference("Ticket.count") do
      click_on "Emitir ticket"
      assert_text "emitido"
    end
    assert_not Ticket.last.monthly?
  end

  test "the same button issues a mensalista ticket with the code" do
    maria = monthly_customers(:maria)
    visit new_ticket_path
    fill_in "Mensalista", with: maria.code
    assert_difference("Ticket.count") do
      click_on "Emitir ticket"
      assert_text "emitido para o mensalista #{maria.name}"
    end
    assert_equal maria, Ticket.last.monthly_customer
  end

  test "mensalista field gets the focus when returning to the entry" do
    visit new_ticket_path
    assert_equal "monthly_customer_code", page.evaluate_script("document.activeElement.id")

    click_on "Emitir ticket"
    assert_text "emitido"
    # Depois da impressão, o ticket volta para a entrada por uma visita do Turbo
    page.execute_script("window.dispatchEvent(new Event('afterprint'))")
    assert_selector "h1", text: "Entrada"
    assert_equal "monthly_customer_code", page.evaluate_script("document.activeElement.id")
  end

  test "entry without login issues and prints the ticket" do
    visit new_ticket_path
    assert_no_link "Pátio"
    assert_link "Entrar"
    take_screenshot

    click_on "Emitir ticket"
    assert_text "emitido"
    assert_selector ".ticket-big-number", text: Ticket.last.number
    take_screenshot
    page.execute_script("window.dispatchEvent(new Event('afterprint'))")
    assert_selector "h1", text: "Entrada"
    assert_equal "monthly_customer_code", page.evaluate_script("document.activeElement.id")
    assert_nil Ticket.last.entry_user
  end
end
