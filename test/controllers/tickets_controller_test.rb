require "test_helper"

class TicketsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:operator) }

  test "root shows the parking lot" do
    get root_url
    assert_response :success
    assert_select "h1", "Pátio"
    assert_select "tbody tr", 2
    assert_select ".btn-entry", 1
    assert_select "a.ticket-number", text: tickets(:parked).number
  end

  test "issues a ticket on entry and shows it" do
    assert_difference("Ticket.parked.count") do
      post tickets_url
    end
    ticket = Ticket.last
    assert_redirected_to ticket_url(ticket)
    assert_equal price_tables(:current), ticket.price_table
    assert_equal users(:operator), ticket.entry_user

    follow_redirect!
    assert_select ".ticket-big-number", text: ticket.number
  end

  test "does not issue a ticket without an active price table" do
    price_tables(:current).update!(active: false)
    assert_no_difference("Ticket.count") do
      post tickets_url
    end
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: /Não há tabela de preços ativa/
  end

  test "lookup by number goes to checkout" do
    ticket = tickets(:parked)
    get lookup_tickets_url, params: { number: ticket.number }
    assert_redirected_to new_ticket_checkout_url(ticket)

    get lookup_tickets_url, params: { number: "#{ticket.id}-#{CheckDigit.compute(ticket.id)}" }
    assert_redirected_to new_ticket_checkout_url(ticket)
  end

  test "lookup of finished ticket shows it" do
    ticket = tickets(:finished)
    get lookup_tickets_url, params: { number: ticket.number }
    assert_redirected_to ticket_url(ticket)
  end

  test "lookup of unknown number" do
    number = Ticket.new(id: 999_999).number
    get lookup_tickets_url, params: { number: number }
    assert_redirected_to tickets_url
    assert_equal "Ticket \"#{number}\" não encontrado.", flash[:alert]
  end

  test "lookup with wrong check digit" do
    ticket = tickets(:parked)
    wrong = ticket.number.sub(/\d\z/) { |d| ((d.to_i + 1) % 10).to_s }
    get lookup_tickets_url, params: { number: wrong }
    assert_redirected_to tickets_url
    assert_match "inválido", flash[:alert]
  end

  test "shows a finished ticket" do
    get ticket_url(tickets(:finished))
    assert_response :success
    assert_select "dd", text: "Pix"
  end

  test "operators cannot cancel tickets" do
    assert_no_difference("Ticket.count") do
      delete ticket_url(tickets(:parked))
    end
    assert_redirected_to root_url
  end

  test "admin cancels a parked ticket" do
    sign_in_as users(:admin)
    assert_difference("Ticket.count", -1) do
      delete ticket_url(tickets(:parked))
    end
    assert_redirected_to tickets_url
  end

  test "does not delete a finished ticket" do
    sign_in_as users(:admin)
    assert_no_difference("Ticket.count") do
      delete ticket_url(tickets(:finished))
    end
    assert_redirected_to ticket_url(tickets(:finished))
  end

  test "history shows today's exits and totals" do
    get history_tickets_url
    assert_response :success
    assert_select "tbody tr", 1
    assert_select ".summary-item.total strong", text: "R$ 15,00"
  end

  test "history filtered by operator" do
    get history_tickets_url, params: { user_id: users(:operator).id }
    assert_select "tbody tr", 0

    get history_tickets_url, params: { user_id: users(:admin).id }
    assert_select "tbody tr", 1
  end

  test "history for another day" do
    get history_tickets_url, params: { date: "2020-01-01" }
    assert_response :success
    assert_select ".empty"
  end

  test "history ignores invalid date" do
    get history_tickets_url, params: { date: "banana" }
    assert_response :success
  end
end
