require "test_helper"

class TicketsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:operator) }

  test "root shows the parking lot" do
    get root_url
    assert_response :success
    assert_select "h1", "Pátio"
    assert_select "tbody tr", 2
    assert_select ".btn-emit", 0
    assert_select "input[name=number]"
    assert_select "a.ticket-number", text: tickets(:parked).number
  end

  test "entry screen" do
    get new_ticket_url
    assert_response :success
    assert_select "h1", "Entrada"
    # Um só formulário e um só botão: o código do mensalista é opcional
    assert_select "form[action=?]", tickets_path, 1 do
      assert_select "input[name=monthly_customer_code]:not([required])"
      assert_select "button.btn-emit:not([disabled])", text: "Emitir ticket"
    end
    assert_select ".entry-screen input[type=submit], .entry-screen button[type=submit]", 1
    assert_select ".entry-stats strong", text: "2"
  end

  test "entry screen without an active price table disables the button" do
    price_tables(:current).update!(active: false)
    get new_ticket_url
    assert_select "button.btn-emit[disabled]"
    assert_select ".alert-error", text: /Não há tabela de preços ativa/
  end

  test "blank mensalista code issues a common ticket" do
    assert_difference("Ticket.parked.count") do
      post tickets_url, params: { monthly_customer_code: "  " }
    end
    assert_not Ticket.last.monthly?
  end

  test "issues a ticket on entry and shows it" do
    assert_difference("Ticket.parked.count") do
      post tickets_url
    end
    ticket = Ticket.last
    assert_redirected_to ticket_url(ticket, entrada: 1)
    assert_equal price_tables(:current), ticket.price_table
    assert_equal users(:operator), ticket.entry_user

    follow_redirect!
    assert_select ".ticket-big-number", text: ticket.number
    assert_select "a[href=?]", new_ticket_path, text: "Emitir próximo ticket"
    assert_select "a", text: "Registrar saída", count: 0
  end

  test "prints automatically only right after issuing" do
    post tickets_url
    follow_redirect!
    assert_select "[data-controller=auto-print][data-auto-print-return-url-value=?]", new_ticket_path
    assert_select "meta[name=turbo-cache-control][content=no-cache]"

    # Recarregar a página não imprime de novo
    get ticket_url(Ticket.last, entrada: 1)
    assert_select "[data-controller=auto-print]", 0
  end

  test "ticket opened from the pátio does not print automatically" do
    get ticket_url(tickets(:parked))
    assert_select "[data-controller=auto-print]", 0
  end

  test "entry screen shows the operator's last ticket for reprint" do
    post tickets_url
    ticket = Ticket.last

    get new_ticket_url
    assert_select ".entry-last .ticket-number", text: ticket.number
    assert_select ".entry-last a[href=?]", ticket_path(ticket, entrada: 1), text: "Reimprimir"
  end

  test "entry screen without tickets from the operator" do
    sign_in_as users(:admin)
    get new_ticket_url
    assert_select ".entry-last", 0
  end

  test "issues a mensalista ticket from the code" do
    maria = monthly_customers(:maria)
    assert_difference("Ticket.parked.count") do
      post tickets_url, params: { monthly_customer_code: maria.code }
    end
    ticket = Ticket.last
    assert_equal maria, ticket.monthly_customer
    assert_redirected_to ticket_url(ticket, entrada: 1)
    assert_equal "Ticket #{ticket.number} emitido para o mensalista Maria Souza.", flash[:notice]

    follow_redirect!
    assert_select ".ticket-monthly", text: "Mensalista"
    assert_select ".details dd", text: /Maria Souza/
    assert_select ".details dd", text: "Sem cobrança (mensalista)"
  end

  test "mensalista code without hyphen also works" do
    post tickets_url, params: { monthly_customer_code: monthly_customers(:maria).code.delete("-") }
    assert_equal monthly_customers(:maria), Ticket.last.monthly_customer
  end

  test "overdue mensalista enters with a warning" do
    late = MonthlyCustomer.create!(name: "Pedro Atrasado", monthly_fee: 200, due_day: 1,
      started_on: 1.month.ago.to_date, vehicles_attributes: [ { plate: "LAT1234" } ])
    assert_difference("Ticket.parked.count") do
      post tickets_url, params: { monthly_customer_code: late.code }
    end
    assert_match(/\AAtenção: (a mensalidade de )?Pedro Atrasado/, flash[:alert])
  end

  test "mensalista in good standing enters without warning" do
    post tickets_url, params: { monthly_customer_code: monthly_customers(:maria).code }
    assert_nil flash[:alert]
  end

  test "history lists monthly payments received that day" do
    monthly_customers(:maria).receive_payment(amount: 350, payment_method: "cash", user: users(:operator))
    get history_tickets_url
    assert_select "table.monthly-payments tbody tr", 1
    assert_select ".summary-item", text: /Mensalidades\s*R\$ 350,00/

    get history_tickets_url, params: { user_id: users(:admin).id }
    assert_select "table.monthly-payments", 0
  end

  test "history lists product sales of the day" do
    Sale.build_from({ products(:coffee).id.to_s => "2" }, user: users(:operator), payment_method: "cash", tendered: 10).save!
    get history_tickets_url
    assert_select "table.sales tbody tr", 1
    assert_select "table.sales td", text: "2× Café"
    assert_select "table.sales button", text: "Cancelar", count: 0 # operador
    assert_select ".summary-item", text: /Vendas\s*R\$ 7,00/

    get history_tickets_url, params: { date: 1.day.ago.to_date.iso8601 }
    assert_select "table.sales tbody tr", 1 # fixture de ontem

    get history_tickets_url, params: { user_id: users(:admin).id }
    assert_select "table.sales", 0
  end

  test "unknown mensalista code does not issue a ticket" do
    code = monthly_customers(:maria).code
    wrong = code.sub(/\d\z/) { |d| ((d.to_i + 1) % 10).to_s }
    assert_no_difference("Ticket.count") do
      post tickets_url, params: { monthly_customer_code: wrong }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Mensalista com código "#{wrong}" não encontrado/
    assert_select "input[name=monthly_customer_code][value=?]", wrong
  end

  test "inactive mensalista does not enter" do
    assert_no_difference("Ticket.count") do
      post tickets_url, params: { monthly_customer_code: monthly_customers(:former).code }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /está inativo/
  end

  test "mensalista already parked does not enter twice" do
    post tickets_url, params: { monthly_customer_code: monthly_customers(:maria).code }
    first = Ticket.last
    assert_no_difference("Ticket.count") do
      post tickets_url, params: { monthly_customer_code: monthly_customers(:maria).code }
    end
    assert_select ".alert-error", text: /já está no pátio \(ticket #{first.number}\)/
  end

  test "pátio shows mensalista tickets without partial amount" do
    ticket = Ticket.create!(entry_user: users(:operator), monthly_customer: monthly_customers(:maria))
    get tickets_url
    assert_select "##{dom_id(ticket)}", text: /Mensalista Maria Souza/
    assert_select "##{dom_id(ticket)} td.num", text: "Mensalista"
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

  test "shows a parked ticket from the pátio" do
    get ticket_url(tickets(:parked))
    assert_select "a", text: "Registrar saída"
    assert_select "a", text: "Emitir próximo ticket", count: 0
  end

  test "ticket shows a barcode that the exit accepts" do
    ticket = tickets(:parked)
    get ticket_url(ticket)
    assert_select ".ticket-title", text: "Rodoviária de Londrina"
    assert_select ".ticket-barcode svg[aria-label=?]", "Código de barras do ticket #{ticket.number}" do
      assert_select "rect", Code128.modules(ticket.barcode_digits).size / 2 + 1 # barras: posições pares
    end

    # O leitor "digita" o número sem hífen, como está no código de barras
    get lookup_tickets_url(number: ticket.barcode_digits)
    assert_redirected_to new_ticket_checkout_path(ticket)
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
    assert_select "tbody tr", 2
    assert_select ".summary-item.total strong", text: "R$ 35,00"
    assert_select ".summary-item.warning strong", text: "R$ 5,00"
    assert_select "tr.discounted", 1
    assert_select ".discount-note", text: /Cliente sem troco/
  end

  test "history splits totals by payment method" do
    ticket = tickets(:parked) # R$ 15
    assert ticket.check_out(at: Time.current, user: users(:operator), payments: { "cash" => 5, "credit" => 10 })

    get history_tickets_url
    assert_select ".summary-item.total strong", text: "R$ 50,00"
    assert_select ".summary-item", text: /Dinheiro\s*R\$ 25,00/  # 20 do fixture + 5
    assert_select ".summary-item", text: /Cartão de crédito\s*R\$ 10,00/
    assert_select ".summary-item", text: /Pix\s*R\$ 15,00/
    assert_select "tr .payment-list li", 2

    get history_tickets_url, params: { user_id: users(:admin).id }
    assert_select ".summary-item", text: /Dinheiro\s*R\$ 0,00/
    assert_select ".summary-item", text: /Pix\s*R\$ 15,00/
  end

  test "history filtered by operator" do
    get history_tickets_url, params: { user_id: users(:operator).id }
    assert_select "tbody tr", 1
    assert_select "tr.discounted", 1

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

  test "entry works without login" do
    sign_out
    get new_ticket_url
    assert_response :success
    assert_select "button.btn-emit", text: "Emitir ticket"
    assert_select ".main-nav a", count: 1, text: "Entrada"
    assert_select ".user-menu a", text: "Entrar"

    assert_difference("Ticket.parked.count") do
      post tickets_url
    end
    ticket = Ticket.last
    assert_nil ticket.entry_user
    assert_redirected_to ticket_url(ticket, entrada: 1)

    follow_redirect!
    assert_response :success
    assert_select ".ticket-big-number", text: ticket.number
    assert_select "a", text: "Registrar saída", count: 0
    assert_select "p", text: /Emitido sem login/

    get new_ticket_url
    assert_select ".entry-last", text: /Último ticket emitido aqui: #{ticket.number}/
  end

  test "mensalista entry works without login" do
    sign_out
    maria = monthly_customers(:maria)
    post tickets_url, params: { monthly_customer_code: maria.code }
    assert_equal maria, Ticket.last.monthly_customer
    assert_nil Ticket.last.entry_user
  end

  test "without login only the ticket just issued can be seen" do
    sign_out
    post tickets_url
    issued = Ticket.last

    get ticket_url(issued) # fora do modo de entrada
    assert_redirected_to new_session_path

    get ticket_url(tickets(:parked), entrada: 1)
    assert_redirected_to new_session_path

    get ticket_url(issued, entrada: 1)
    assert_response :success
  end

  test "the rest still requires login" do
    sign_out
    get tickets_url
    assert_redirected_to new_session_path
    get history_tickets_url
    assert_redirected_to new_session_path
    get lookup_tickets_url(number: tickets(:parked).number)
    assert_redirected_to new_session_path
    delete ticket_url(tickets(:parked))
    assert_redirected_to new_session_path
    get new_ticket_checkout_url(tickets(:parked))
    assert_redirected_to new_session_path
  end

  test "signed-in entry still records the operator" do
    post tickets_url
    assert_equal users(:operator), Ticket.last.entry_user
  end
end
