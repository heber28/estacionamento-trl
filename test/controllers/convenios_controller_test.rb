require "test_helper"

class ConveniosControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = usuarios(:admin)
    @agreement = convenios(:acme)
  end

  test "operators cannot manage agreements" do
    sign_in_as(usuarios(:operator))
    get convenios_path
    assert_redirected_to root_path

    assert_no_difference("Convenio.count") do
      post convenios_path, params: { convenio: { company_name: "X", free_minutes: 60 } }
    end
  end

  test "lists agreements" do
    sign_in_as(@admin)
    get convenios_path
    assert_response :success
    assert_select "tbody tr", 2
    assert_select "##{dom_id(@agreement)} td", text: "1h"
  end

  test "filters by company ignoring case and accents" do
    bakery = Convenio.create!(company_name: "Padaria Pão Quente", free_minutes: 90)
    sign_in_as(@admin)

    get convenios_path, params: { empresa: "  PAO  pad " }
    assert_select "tbody tr", 1
    assert_select "##{dom_id(bakery)}"
    assert_select "input[name=empresa][value=?]", "PAO pad"
    assert_select "a[href=?]", convenios_path, text: "Ver todos"

    get convenios_path, params: { empresa: "Ninguém" }
    assert_select "tbody", 0
    assert_select "p", text: /Nenhum convênio com a empresa "Ninguém"/

    get convenios_path, params: { empresa: " " }
    assert_select "tbody tr", 3
  end

  test "creates an agreement" do
    sign_in_as(@admin)
    assert_difference("Convenio.count") do
      post convenios_path, params: { convenio: { company_name: "Padaria Pão Quente", free_minutes: 90 } }
    end
    assert_redirected_to convenios_path
    agreement = Convenio.last
    assert_equal "Padaria Pão Quente", agreement.company_name
    assert_equal 90, agreement.free_minutes
    assert agreement.active?
  end

  test "creates an unlimited agreement" do
    sign_in_as(@admin)
    assert_difference("Convenio.count") do
      post convenios_path, params: { convenio: { company_name: "Hotel Central", unlimited: "1" } }
    end
    agreement = Convenio.last
    assert agreement.unlimited?
    get convenios_path
    assert_select "##{dom_id(agreement)} td", text: "Sem limite"
    get edit_convenio_path(agreement)
    assert_select "input[name='convenio[free_minutes]'][disabled]"
  end

  test "rejects an invalid agreement" do
    sign_in_as(@admin)
    assert_no_difference("Convenio.count") do
      post convenios_path, params: { convenio: { company_name: "", free_minutes: 0 } }
    end
    assert_response :unprocessable_content
  end

  test "updates and deactivates an agreement" do
    sign_in_as(@admin)
    patch convenio_path(@agreement), params: { convenio: { free_minutes: 120, active: "0" } }
    assert_redirected_to convenios_path
    @agreement.reload
    assert_equal 120, @agreement.free_minutes
    assert_not @agreement.active?
  end

  test "operators cannot see the agreement report" do
    sign_in_as(usuarios(:operator))
    get report_convenio_path(@agreement)
    assert_redirected_to root_path
  end

  test "report lists only the agreement's exits in the period" do
    travel_to Time.zone.local(2026, 5, 20, 12)
    first = check_out_with(@agreement, entered_at: Time.zone.local(2026, 5, 1, 8), minutes: 30)
    last = check_out_with(@agreement, entered_at: Time.zone.local(2026, 5, 10, 22, 0), minutes: 90, payments: { "cash" => 10 })
    before = check_out_with(@agreement, entered_at: Time.zone.local(2026, 4, 30, 8), minutes: 30)
    hotel = Convenio.create!(company_name: "Hotel Central", unlimited: true)
    other = check_out_with(hotel, entered_at: Time.zone.local(2026, 5, 5, 8), minutes: 300)

    sign_in_as(@admin)
    get report_convenio_path(@agreement, from: "2026-05-01", to: "2026-05-10")
    assert_response :success
    assert_select ".agreement-report tbody tr", 2
    assert_select "##{dom_id(first)}"
    assert_select "##{dom_id(last)}"
    assert_select "##{dom_id(before)}", 0
    assert_select "##{dom_id(other)}", 0
    assert_select ".report-count", text: "2"
    assert_select ".a4-report-signatures.print-only p", 2
    assert_select ".report-free-time", text: "1h30" # 30 min + 1h do convênio
    assert_select ".report-free-value", text: "6,00" # 30% de 10 + 10
    assert_select ".report-paid", text: "10,00"

    get report_convenio_path(hotel, from: "2026-05-01", to: "2026-05-10")
    assert_select ".report-free-time", text: "5h"
    assert_select ".report-free-value", text: "9,00" # 30% de 30
  end

  test "report defaults to the current month and tolerates bad dates" do
    travel_to Time.zone.local(2026, 5, 20, 12)
    sign_in_as(@admin)
    get report_convenio_path(@agreement, from: "xx", to: "")
    assert_response :success
    assert_select "input[name=from][value='2026-05-01']"
    assert_select "input[name=to][value='2026-05-20']"
    assert_select ".empty"

    get report_convenio_path(@agreement, from: "2026-05-10", to: "2026-05-01")
    assert_select "input[name=from][value='2026-05-01']"
    assert_select "input[name=to][value='2026-05-10']"
  end

  private
    def check_out_with(agreement, entered_at:, minutes:, payments: {})
      ticket = Ticket.create!(entry_user: @admin, entered_at: entered_at)
      assert ticket.check_out(at: entered_at + minutes.minutes, user: @admin, agreement: agreement, payments: payments),
        ticket.errors.full_messages.to_sentence
      ticket
    end
end
