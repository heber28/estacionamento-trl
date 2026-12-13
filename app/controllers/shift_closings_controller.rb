# Fechamento de turno com contagem às cegas: o operador informa o dinheiro
# contado sem ver o valor esperado, que só aparece depois de fechar.
class ShiftClosingsController < ApplicationController
  include MoneyParams

  before_action :set_shift_closing, only: :show

  # Fechamentos de um dia. Operadores veem só os próprios.
  def index
    @date = parse_date(params[:date]) || Date.current
    if current_user.admin?
      @operators = User.ordered
      @operator = @operators.find { |user| user.id.to_s == params[:user_id].to_s }
    else
      @operator = current_user
    end
    closings = ShiftClosing.closed_on(@date)
    closings = closings.where(user: @operator) if @operator
    @shift_closings = closings.includes(:user).order(closed_at: :desc)
  end

  def show
  end

  def new
    @shift_closing = ShiftClosing.open_for(current_user)
    load_open_shift
  end

  def create
    @shift_closing = ShiftClosing.open_for(current_user)
    @shift_closing.notes = params.dig(:shift_closing, :notes)
    counted_cash = parse_money(params.dig(:shift_closing, :counted_cash))

    if counted_cash == :invalid
      @shift_closing.errors.add(:counted_cash, :not_a_number)
    elsif counted_cash.nil?
      @shift_closing.errors.add(:counted_cash, :blank)
    else
      @shift_closing.counted_cash = counted_cash
      return redirect_to @shift_closing, notice: t("shift_closings.created") if @shift_closing.save
    end

    load_open_shift
    render :new, status: :unprocessable_content
  end

  private
    def set_shift_closing
      @shift_closing = ShiftClosing.find(params.expect(:id))
      unless current_user.admin? || @shift_closing.user == current_user
        redirect_to shift_closings_path, alert: t("authorization.admin_only")
      end
    end

    # Só a quantidade de recebimentos: os valores ficam ocultos até fechar
    def load_open_shift
      receipts = @shift_closing.receipts
      @counts = { parking: receipts.tickets.count, monthly: receipts.monthly_payments.count, sales: receipts.sales.count }
    end

    def parse_date(value)
      Date.iso8601(value) if value.present?
    rescue Date::Error
      nil
    end
end
