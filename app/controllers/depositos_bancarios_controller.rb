# Dinheiro dos turnos fechados e valores iniciais: o que falta depositar no banco e os depósitos
# já feitos. Só para administradores.
class DepositosBancariosController < ApplicationController
  include MoneyParams

  before_action :require_admin
  before_action :set_deposit, only: %i[ show destroy ]

  # A depositar e os depósitos de um mês (?mes=2027-01)
  def index
    @deposit = DepositoBancario.new(deposited_on: Date.current)
    @selected_ids = @selected_initial_ids = []
    load_lists
  end

  def show
  end

  def create
    @deposit = DepositoBancario.new(user: current_user, notes: deposit_params[:notes],
                                    deposited_on: deposit_params[:deposited_on])
    @selected_ids = Array(deposit_params[:shift_closing_ids]).compact_blank
    @selected_initial_ids = Array(deposit_params[:initial_amount_ids]).compact_blank
    amount = parse_money(deposit_params[:amount])

    if amount == :invalid
      @deposit.errors.add(:amount, :not_a_number)
    elsif amount.nil?
      @deposit.errors.add(:amount, :blank)
    else
      @deposit.amount = amount
      if @deposit.register(@selected_ids, @selected_initial_ids)
        return redirect_to @deposit,
          notice: t("depositos_bancarios.created", amount: helpers.number_to_currency(@deposit.amount))
      end
    end

    load_lists
    render :index, status: :unprocessable_content
  end

  def destroy
    @deposit.destroy!
    redirect_to depositos_bancarios_path, status: :see_other,
      notice: t("depositos_bancarios.destroyed", amount: helpers.number_to_currency(@deposit.amount))
  end

  private
    def set_deposit
      @deposit = DepositoBancario.find(params.expect(:id))
    end

    def load_lists
      @pending = FechamentoDeTurno.to_deposit.includes(:user).order(:closed_at).to_a
      @pending_initial = ValorInicial.to_deposit.order(:dated_on, :id).to_a
      @month = parse_month(params[:mes]) || Date.current.beginning_of_month
      @deposits = DepositoBancario.deposited_in_month(@month).includes(:user, :shift_closings, :initial_amounts).recent_first.to_a
    end

    def deposit_params
      params.expect(deposito_bancario: [ :amount, :deposited_on, :notes, { shift_closing_ids: [], initial_amount_ids: [] } ])
    end

    def parse_month(value)
      Date.strptime(value, "%Y-%m") if value.present?
    rescue Date::Error
      nil
    end
end
