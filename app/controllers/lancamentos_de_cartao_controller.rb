# Lançamentos de cartão importados do extrato bancário em txt: envio do arquivo,
# conferência, confirmação e lista de um mês. Só para administradores.
class LancamentosDeCartaoController < ApplicationController
  MAX_FILE_SIZE = 5.megabytes

  before_action :require_admin

  # Lançamentos creditados num mês (?mes=2027-01)
  def index
    load_entries
  end

  # Mostra o que será importado; nada é gravado ainda
  def preview
    file = params[:file]
    if !file.respond_to?(:read)
      reject t("lancamentos_de_cartao.errors.no_file")
    elsif file.size > MAX_FILE_SIZE
      reject t("lancamentos_de_cartao.errors.too_large")
    else
      @statement = ExtratoDeCartao.new(file.read)
      reject @statement.error unless @statement.valid?
    end
  end

  def create
    statement = ExtratoDeCartao.new(params[:content].to_s)
    return reject(statement.error) unless statement.valid?

    imported = statement.import!(current_user)
    last_date = statement.entries.map(&:credited_on).max
    redirect_to month_path(last_date), notice: t("lancamentos_de_cartao.created", count: imported.size)
  end

  def destroy
    entry = LancamentoDeCartao.find(params.expect(:id))
    entry.destroy!
    redirect_to month_path(entry.credited_on), status: :see_other,
      notice: t("lancamentos_de_cartao.destroyed", amount: helpers.number_to_currency(entry.net_amount))
  end

  private
    def reject(message)
      @error = message
      load_entries
      render :index, status: :unprocessable_content
    end

    def month_path(date)
      lancamentos_de_cartao_path(mes: date.strftime("%Y-%m"))
    end

    def load_entries
      @month = parse_month(params[:mes]) || Date.current.beginning_of_month
      @card_entries = LancamentoDeCartao.credited_in_month(@month).includes(:user).recent_first.to_a
    end

    def parse_month(value)
      Date.strptime(value, "%Y-%m") if value.present?
    rescue Date::Error
      nil
    end
end
