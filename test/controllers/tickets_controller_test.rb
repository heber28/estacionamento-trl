require "test_helper"

class TicketsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as usuarios(:operator) }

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
    # Botão do ticket comum e, separado, a entrada de mensalista com o código
    assert_select "form[action=?]", tickets_path, 2
    assert_select "form.button_to button.btn-emit:not([disabled])", text: "Emitir ticket"
    assert_select "form.button_to input[name=monthly_customer_code]", 0
    assert_select "form.monthly-entry" do
      assert_select "input[name=monthly_customer_code][required]"
      assert_select "input[type=submit][value=?]:not([disabled])", "Entrada de mensalista"
    end
    assert_select ".entry-stats strong", text: "2"
  end

  test "entry screen without an active price table disables the button" do
    tabelas_de_preco(:current).update!(active: false)
    get new_ticket_url
    assert_select "button.btn-emit[disabled]"
    assert_select "form.monthly-entry input[type=submit][disabled]"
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
    assert_equal tabelas_de_preco(:current), ticket.price_table
    assert_equal usuarios(:operator), ticket.entry_user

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
    sign_in_as usuarios(:admin)
    get new_ticket_url
    assert_select ".entry-last", 0
  end

  test "issues a mensalista ticket from the code" do
    maria = mensalistas(:maria)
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

  test "mensalista code without leading zeros also works" do
    post tickets_url, params: { monthly_customer_code: mensalistas(:maria).id.to_s }
    assert_equal mensalistas(:maria), Ticket.last.monthly_customer
  end

  test "overdue mensalista enters with a warning" do
    late = Mensalista.create!(name: "Pedro Atrasado", monthly_fee: 200, due_day: 1,
      started_on: 1.month.ago.to_date, vehicles_attributes: [ { plate: "LAT1234" } ])
    assert_difference("Ticket.parked.count") do
      post tickets_url, params: { monthly_customer_code: late.code }
    end
    assert_match(/\AAtenção: (a mensalidade de )?Pedro Atrasado/, flash[:alert])
  end

  test "mensalista in good standing enters without warning" do
    post tickets_url, params: { monthly_customer_code: mensalistas(:maria).code }
    assert_nil flash[:alert]
  end

  test "history lists monthly payments received that day" do
    mensalistas(:maria).receive_payment(amount: 350, payment_method: "cash", user: usuarios(:operator))
    get history_tickets_url
    assert_select "table.monthly-payments tbody tr", 1
    assert_select ".summary-item", text: money_text("Mensalidades %s", 350)

    get history_tickets_url, params: { user_id: usuarios(:admin).id }
    assert_select "table.monthly-payments", 0
  end

  test "unknown mensalista code does not issue a ticket" do
    wrong = (Mensalista.maximum(:id) + 1).to_s.rjust(4, "0")
    assert_no_difference("Ticket.count") do
      post tickets_url, params: { monthly_customer_code: wrong }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Mensalista com código "#{wrong}" não encontrado/
    assert_select "input[name=monthly_customer_code][value=?]", wrong
  end

  test "inactive mensalista does not enter" do
    assert_no_difference("Ticket.count") do
      post tickets_url, params: { monthly_customer_code: mensalistas(:former).code }
    end
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /está inativo/
  end

  test "mensalista already parked does not enter twice" do
    post tickets_url, params: { monthly_customer_code: mensalistas(:maria).code }
    first = Ticket.last
    assert_no_difference("Ticket.count") do
      post tickets_url, params: { monthly_customer_code: mensalistas(:maria).code }
    end
    assert_select ".alert-error", text: /já está no pátio \(ticket #{first.number}\)/
  end

  test "pátio shows mensalista tickets without partial amount" do
    ticket = Ticket.create!(entry_user: usuarios(:operator), monthly_customer: mensalistas(:maria))
    get tickets_url
    assert_select "##{dom_id(ticket)}", text: /Mensalista Maria Souza/
    assert_select "##{dom_id(ticket)} td.num", text: "Mensalista"
  end

  test "does not issue a ticket without an active price table" do
    tabelas_de_preco(:current).update!(active: false)
    assert_no_difference("Ticket.count") do
      post tickets_url
    end
    assert_response :unprocessable_content
    assert_select ".alert-error li", text: /Não há tabela de preços ativa/
  end

  test "lookup by number goes to checkout" do
    ticket = tickets(:parked)
    get lookup_tickets_url, params: { number: ticket.number }
    assert_redirected_to new_ticket_saida_url(ticket)

    get lookup_tickets_url, params: { number: "#{ticket.id}-#{DigitoVerificador.compute(ticket.id)}" }
    assert_redirected_to new_ticket_saida_url(ticket)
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
    assert_redirected_to new_ticket_saida_path(ticket)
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
    sign_in_as usuarios(:admin)
    assert_difference("Ticket.count", -1) do
      delete ticket_url(tickets(:parked))
    end
    assert_redirected_to tickets_url
  end

  test "does not delete a finished ticket" do
    sign_in_as usuarios(:admin)
    assert_no_difference("Ticket.count") do
      delete ticket_url(tickets(:finished))
    end
    assert_redirected_to ticket_url(tickets(:finished))
  end

  test "history shows today's exits and totals" do
    get history_tickets_url
    assert_response :success
    assert_select "tbody tr", 2
    assert_select ".summary-item.total strong", text: money(35)
    assert_select ".summary-item.warning strong", text: money(5)
    assert_select "tr.discounted", 1
    assert_select ".discount-note", text: /Cliente sem troco/
  end

  test "history splits totals by payment method" do
    ticket = tickets(:parked) # R$ 15
    assert ticket.check_out(at: Time.current, user: usuarios(:operator), payments: { "cash" => 5, "credit" => 10 })

    get history_tickets_url
    assert_select ".summary-item.total strong", text: money(50)
    assert_select ".summary-item", text: money_text("Dinheiro %s", 25)  # 20 do fixture + 5
    assert_select ".summary-item", text: money_text("Cartão de crédito %s", 10)
    assert_select ".summary-item", text: money_text("Pix %s", 15)
    assert_select "tr .payment-list li", 2

    get history_tickets_url, params: { user_id: usuarios(:admin).id }
    assert_select ".summary-item", text: money_text("Dinheiro %s", 0)
    assert_select ".summary-item", text: money_text("Pix %s", 15)
  end

  test "history filtered by operator" do
    get history_tickets_url, params: { user_id: usuarios(:operator).id }
    assert_select "tbody tr", 1
    assert_select "tr.discounted", 1

    get history_tickets_url, params: { user_id: usuarios(:admin).id }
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
    maria = mensalistas(:maria)
    post tickets_url, params: { monthly_customer_code: maria.code }
    assert_equal maria, Ticket.last.monthly_customer
    assert_nil Ticket.last.entry_user
  end

  test "without login only the ticket just issued can be seen" do
    sign_out
    post tickets_url
    issued = Ticket.last

    get ticket_url(issued) # fora do modo de entrada
    assert_redirected_to new_sessao_path

    get ticket_url(tickets(:parked), entrada: 1)
    assert_redirected_to new_sessao_path

    get ticket_url(issued, entrada: 1)
    assert_response :success
  end

  test "the rest still requires login" do
    sign_out
    get tickets_url
    assert_redirected_to new_sessao_path
    get history_tickets_url
    assert_redirected_to new_sessao_path
    get lookup_tickets_url(number: tickets(:parked).number)
    assert_redirected_to new_sessao_path
    delete ticket_url(tickets(:parked))
    assert_redirected_to new_sessao_path
    get new_ticket_saida_url(tickets(:parked))
    assert_redirected_to new_sessao_path
  end

  test "signed-in entry still records the operator" do
    post tickets_url
    assert_equal usuarios(:operator), Ticket.last.entry_user
  end
end
