require "test_helper"

class TicketsPerdidosControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as usuarios(:operator)
  end

  def field_time(time)
    time.strftime("%Y-%m-%dT%H:%M")
  end

  test "requires login" do
    sign_out
    get new_ticket_perdido_url
    assert_redirected_to new_sessao_url
  end

  test "shows the form" do
    get new_ticket_perdido_url
    assert_response :success
    assert_select "input[type=datetime-local][name=entered_at]"
    assert_select "input[type=datetime-local][name=exited_at]"
  end

  test "creates a lost ticket and goes to checkout with the informed exit time" do
    entered_at = 3.hours.ago.change(sec: 0)
    exited_at = entered_at + 90.minutes

    assert_difference -> { Ticket.where(lost: true).count } do
      post tickets_perdidos_url, params: { entered_at: field_time(entered_at), exited_at: field_time(exited_at) }
    end

    ticket = Ticket.last
    assert ticket.lost?
    assert ticket.parked?
    assert_equal entered_at, ticket.entered_at
    assert_equal usuarios(:operator), ticket.entry_user
    assert_redirected_to new_ticket_saida_url(ticket, saida: exited_at.to_i)

    follow_redirect!
    assert_select ".badge", text: "Ticket perdido"
    assert ticket.issued_later?
    assert_select ".amount", text: money(15)
    assert_select "input[name=exited_at][value=?]", exited_at.to_i.to_s

    post ticket_saida_url(ticket), params: { exited_at: exited_at.to_i, payments: { cash: "15" } }
    assert_redirected_to ticket_url(ticket)
    ticket.reload
    assert_equal exited_at, ticket.exited_at
    assert_equal BigDecimal("15"), ticket.amount
  end

  test "rejects exit before entry" do
    assert_no_difference -> { Ticket.count } do
      post tickets_perdidos_url, params: { entered_at: field_time(1.hour.ago), exited_at: field_time(2.hours.ago) }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "O horário de saída não pode ser anterior à entrada."
  end

  test "rejects entry in the future and missing times" do
    assert_no_difference -> { Ticket.count } do
      post tickets_perdidos_url, params: { entered_at: field_time(1.hour.from_now), exited_at: "" }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: "Entrada não pode ser no futuro"
    assert_select ".alert-error li", text: "Informe o horário de saída."
  end

  test "rejects exit time inside an already closed shift" do
    FechamentoDeTurno.create!(user: usuarios(:operator), counted_cash: 0, closed_at: 30.minutes.ago)

    assert_no_difference -> { Ticket.count } do
      post tickets_perdidos_url, params: { entered_at: field_time(3.hours.ago), exited_at: field_time(1.hour.ago) }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: /turno seu que já foi fechado/
  end

  test "checkout of a regular ticket ignores the informed exit time" do
    ticket = tickets(:parked)
    get new_ticket_saida_url(ticket, saida: 1.hour.ago.to_i)
    assert_select ".amount", text: money(15)
  end
end
