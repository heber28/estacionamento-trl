require "application_system_test_case"

class EntryTest < ApplicationSystemTestCase
  setup { sign_in_as users(:operator) }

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
end
