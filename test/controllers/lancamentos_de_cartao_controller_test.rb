require "test_helper"

class LancamentosDeCartaoControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as usuarios(:admin)
    TaxaDeCartao.create!(payment_method: "debit", percentage: "1.6054", days_to_credit: 1)
    TaxaDeCartao.create!(payment_method: "credit", percentage: "2.7142", days_to_credit: 30)
  end

  test "operators have no access" do
    sign_in_as usuarios(:operator)
    get lancamentos_de_cartao_path
    assert_redirected_to root_path
    send_file_to_preview
    assert_redirected_to root_path
    assert_no_difference("LancamentoDeCartao.count") { post lancamentos_de_cartao_path, params: { content: file_fixture("extrato_caixa.txt").read } }
  end

  test "previews, imports once, lists by month and deletes" do
    get depositos_bancarios_path
    assert_select "a[href=?]", lancamentos_de_cartao_path

    assert_no_difference("LancamentoDeCartao.count") { send_file_to_preview }
    assert_response :success
    assert_select ".card-entries tbody tr", 2
    content = css_select("input[name=content]").first["value"]
    assert_no_match(/99887766/, response.body)

    assert_difference("LancamentoDeCartao.count", 2) { 2.times { post lancamentos_de_cartao_path, params: { content: content } } }
    assert_redirected_to lancamentos_de_cartao_path(mes: "2025-05")
    follow_redirect!
    assert_select ".card-entries tbody tr", 2
    assert_select ".card-entries tfoot", text: /#{Regexp.escape(money(1581.6))}/
    get lancamentos_de_cartao_path
    assert_select ".card-entries", 0

    send_file_to_preview
    assert_select ".skipped-entries", text: /2 lançamentos já importados/
    assert_select "input[name=content]", 0

    assert_difference("LancamentoDeCartao.count", -1) { delete lancamento_de_cartao_path(LancamentoDeCartao.first) }
    assert_redirected_to lancamentos_de_cartao_path(mes: "2025-05")
  end

  test "shows errors for a missing or wrong file" do
    post preview_lancamentos_de_cartao_path
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /Escolha o arquivo/

    post lancamentos_de_cartao_path, params: { content: "x" }
    assert_response :unprocessable_content
    assert_select ".alert-error", text: /formato/
  end

  private
    def send_file_to_preview
      post preview_lancamentos_de_cartao_path, params: { file: file_fixture_upload("extrato_caixa.txt", "text/plain") }
    end
end
