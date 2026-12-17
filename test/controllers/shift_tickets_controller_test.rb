require "test_helper"

class ShiftTicketsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @operator = users(:operator)
    @ticket = tickets(:discounted) # saída há 30 min, devido 25, pago 20 em dinheiro
    sign_in_as users(:admin)
  end

  test "operators cannot correct shifts" do
    sign_in_as @operator
    closing = close_shift

    get new_shift_ticket_path(shift_closing_id: closing)
    assert_redirected_to root_path
    get edit_shift_ticket_path(@ticket)
    assert_redirected_to root_path
    assert_no_difference([ "Ticket.count", "ShiftCorrection.count" ]) do
      post shift_tickets_path, params: include_params(closing)
      patch shift_ticket_path(@ticket), params: { payments: { pix: "25" }, reason: "x" }
      delete shift_ticket_path(@ticket), params: { reason: "x" }
    end
    get shift_closing_path(closing)
    assert_select "a", text: "Corrigir", count: 0
    assert_select "a", text: "Incluir ticket", count: 0
  end

  test "changes the payment in a closed shift and recalculates it" do
    closing = close_shift
    get shift_closing_path(closing)
    assert_select "a[href=?]", edit_shift_ticket_path(@ticket), text: "Corrigir"

    get edit_shift_ticket_path(@ticket)
    assert_response :success
    assert_select "input[name='payments[cash]'][value=?]", "20,00"

    patch shift_ticket_path(@ticket), params: { payments: { cash: "10", pix: "15" }, cash_tendered: "50", reason: "Pagou parte em Pix" }
    assert_redirected_to closing

    @ticket.reload
    assert_equal 25, @ticket.amount
    assert_nil @ticket.discount_reason
    assert_equal({ "cash" => 10, "pix" => 15 }, @ticket.payments.to_h { |p| [ p.payment_method, p.amount ] })
    closing.reload
    assert_equal 10, closing.expected_cash
    assert_equal 15, closing.expected_pix
    assert_equal 20, closing.counted_cash
    assert_equal 10, closing.cash_difference

    correction = ShiftCorrection.last
    assert correction.payment_changed?
    assert_equal users(:admin), correction.admin
    assert_equal @operator, correction.operator
    assert_equal 20, correction.before_data["amount"].to_d
    assert_equal 25, correction.after_data["amount"].to_d

    follow_redirect!
    assert_select ".shift-corrections td", text: "Pagou parte em Pix"
    assert_select ".shift-corrections td", text: "25,00 (Dinheiro 10,00 + Pix 15,00)"
  end

  test "invalid change keeps the original payment" do
    closing = close_shift
    [ { payments: { cash: "30" }, reason: "x" },                    # acima do devido
      { payments: { cash: "10" }, reason: "x" },                    # desconto sem motivo
      { payments: { cash: "abc" }, reason: "x" },
      { payments: { cash: "25" }, reason: " " } ].each do |params|  # sem motivo da correção
      assert_no_difference("ShiftCorrection.count") { patch shift_ticket_path(@ticket), params: params }
      assert_response :unprocessable_content
      assert_select ".alert-error"
      assert_equal [ 20 ], @ticket.reload.payments.map(&:amount)
      assert_equal 20, @ticket.amount
    end
    assert_equal 20, closing.reload.expected_cash
  end

  test "removes a ticket from a closed shift and keeps the record" do
    closing = close_shift
    assert_no_difference("Ticket.count") { delete shift_ticket_path(@ticket), params: { reason: "" } }
    assert_response :unprocessable_content

    assert_difference("Ticket.count" => -1, "Payment.count" => -1, "ShiftCorrection.count" => 1) do
      delete shift_ticket_path(@ticket), params: { reason: "Lançado duas vezes" }
    end
    assert_redirected_to closing
    assert_equal 0, closing.reload.expected_cash
    assert_equal 0, closing.receipts_count
    assert_equal 20, closing.cash_difference

    follow_redirect!
    assert_select ".shift-corrections td", text: "Ticket #{@ticket.number}"
    assert_select ".shift-corrections td", text: "Lançado duas vezes"
  end

  test "includes a new ticket in a closed shift" do
    closing = close_shift
    get new_shift_ticket_path(include_params(closing).slice(:shift_closing_id, :entered_at, :exited_at))
    assert_response :success
    assert_select ".amount", text: money(15)

    assert_difference([ "Ticket.count", "ShiftCorrection.count" ]) do
      post shift_tickets_path, params: include_params(closing)
    end
    assert_redirected_to closing
    assert_equal @operator, Ticket.last.exit_user
    assert_equal 15, closing.reload.expected_pix
    assert_equal 20, closing.expected_cash
    assert_equal 2, closing.receipts_count
    assert ShiftCorrection.last.ticket_included?
  end

  test "includes a ticket left in the parking lot" do
    closing = close_shift
    parked = tickets(:parked)
    assert_no_difference("Ticket.count") do
      post shift_tickets_path, params: include_params(closing).merge(number: parked.number, entered_at: "", payments: { cash: "15" })
    end
    assert_redirected_to closing
    assert parked.reload.checked_out?
    assert_equal 35, closing.reload.expected_cash
  end

  test "rejects an inclusion outside the shift or incomplete" do
    closing = close_shift
    valid = include_params(closing)
    [ { exited_at: input_time(1.day.from_now) }, { exited_at: "" }, { entered_at: "" }, { entered_at: input_time(Time.current) },
      { number: @ticket.number }, { number: "999" }, { payments: { pix: "99" } }, { reason: "" } ].each do |change|
      assert_no_difference([ "Ticket.count", "ShiftCorrection.count" ], change.inspect) do
        post shift_tickets_path, params: valid.merge(change)
      end
      assert_response :unprocessable_content
      assert_select ".alert-error"
    end

    # Antes do início do turno seguinte
    travel 1.hour do
      get new_shift_ticket_path(user_id: @operator.id, entered_at: valid[:entered_at], exited_at: valid[:exited_at])
      assert_select ".alert-error", text: /dentro deste turno/
    end
  end

  test "corrects the open shift" do
    get new_shift_closing_path(user_id: @operator.id)
    assert_select "a", text: "Incluir ticket"

    delete shift_ticket_path(@ticket), params: { reason: "Engano" }
    assert_redirected_to new_shift_closing_path(user_id: @operator.id)
    follow_redirect!
    assert_select ".shift-expected-cash", text: money(0)
    assert_select ".shift-corrections td", text: "Engano"
  end

  test "mensalista ticket has no payment to change" do
    ticket = Ticket.create!(monthly_customer: monthly_customers(:maria), entered_at: 1.hour.ago)
    assert ticket.check_out(at: Time.current, user: @operator)
    get edit_shift_ticket_path(ticket)
    assert_response :success
    assert_select "input[name='payments[cash]']", 0
    patch shift_ticket_path(ticket), params: { payments: { cash: "10" }, reason: "x" }
    assert_response :unprocessable_content
  end

  test "parked ticket cannot be corrected" do
    delete shift_ticket_path(tickets(:parked)), params: { reason: "x" }
    assert_redirected_to tickets(:parked)
    assert Ticket.exists?(tickets(:parked).id)
  end

  private
    def close_shift
      ShiftClosing.create!(user: @operator, counted_cash: 20)
    end

    # 90 min na tabela atual: 10 + 5
    def include_params(closing)
      { shift_closing_id: closing.id, entered_at: input_time(100.minutes.ago), exited_at: input_time(10.minutes.ago),
        payments: { pix: "15" }, reason: "Esquecido" }
    end

    def input_time(time)
      time.strftime("%Y-%m-%dT%H:%M")
    end
end
