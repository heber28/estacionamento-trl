# Lançamentos de cartão do extrato bancário: cadastro e lista de um mês. Só para
# administradores.
class LancamentosDeCartaoController < ApplicationController
  include MoneyParams

  AMOUNTS = %i[ gross_amount admin_fee net_amount ].freeze

  before_action :require_admin

  # Lançamentos creditados num mês (?mes=2027-01)
  def index
    # Repete a data e o cartão do último cadastro, para digitar o extrato em sequência
    last = LancamentoDeCartao.find_by(id: flash[:last_card_entry_id])
    @card_entry = LancamentoDeCartao.new(credited_on: last&.credited_on, payment_method: last&.payment_method)
    load_entries
  end

  def create
    values = params.expect(lancamento_de_cartao: [ :payment_method, :credited_on, *AMOUNTS ])
    @card_entry = LancamentoDeCartao.new(user: current_user, payment_method: values[:payment_method],
                                         credited_on: values[:credited_on])
    # O texto ilegível vai para o modelo, que recusa com "não é um número"
    AMOUNTS.each do |name|
      amount = parse_money(values[name])
      @card_entry[name] = amount == :invalid ? "x" : amount
    end

    if @card_entry.save
      flash[:last_card_entry_id] = @card_entry.id
      redirect_to month_path(@card_entry),
        notice: t("lancamentos_de_cartao.created", amount: helpers.number_to_currency(@card_entry.net_amount))
    else
      load_entries
      render :index, status: :unprocessable_content
    end
  end

  def destroy
    card_entry = LancamentoDeCartao.find(params.expect(:id))
    card_entry.destroy!
    redirect_to month_path(card_entry), status: :see_other,
      notice: t("lancamentos_de_cartao.destroyed", amount: helpers.number_to_currency(card_entry.net_amount))
  end

  private
    def month_path(card_entry)
      lancamentos_de_cartao_path(mes: card_entry.credited_on.strftime("%Y-%m"))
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
