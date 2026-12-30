# Fechamento de turno: o operador confere os recebimentos do turno, informa
# o dinheiro contado e o sistema calcula a diferença.
class FechamentosDeTurnoController < ApplicationController
  include MoneyParams

  # Quem fecha o próprio turno sai do sistema, mas ainda pode ver e imprimir o
  # comprovante, no mesmo navegador, até o próximo login.
  allow_unauthenticated_access only: :show
  before_action :require_authentication_unless_just_closed, only: :show
  before_action :set_shift_closing, only: :show
  before_action :require_admin, only: :report

  # Fechamentos de um dia. Operadores veem só os próprios.
  def index
    @date = parse_date(params[:date]) || Date.current
    if current_user.admin?
      @operators = Usuario.ordered
      @operator = @operators.find { |user| user.id.to_s == params[:user_id].to_s }
    else
      @operator = current_user
    end
    closings = FechamentoDeTurno.closed_on(@date)
    closings = closings.where(user: @operator) if @operator
    @shift_closings = closings.includes(:user, :closed_by).order(closed_at: :desc)
  end

  def show
    render :closed, layout: "sessoes" unless authenticated?
  end

  # Resumo de todos os turnos fechados num dia (admin)
  def report
    @report = ResumoDeTurnosDoDia.new(parse_date(params[:date]) || Date.current)
  end

  # Admin pode fechar o turno de outro operador (?user_id=)
  def new
    @shift_closing = FechamentoDeTurno.open_for(shift_operator)
    load_open_shift
  end

  def create
    @shift_closing = FechamentoDeTurno.open_for(shift_operator)
    @shift_closing.closed_by = current_user
    @shift_closing.notes = params.dig(:fechamento_de_turno, :notes)
    counted_cash = parse_money(params.dig(:fechamento_de_turno, :counted_cash))

    if counted_cash == :invalid
      @shift_closing.errors.add(:counted_cash, :not_a_number)
    elsif counted_cash.nil?
      @shift_closing.errors.add(:counted_cash, :blank)
    else
      @shift_closing.counted_cash = counted_cash
      if @shift_closing.save
        sign_out_after_closing unless @shift_closing.closed_by_other?
        return redirect_to @shift_closing, notice: created_notice
      end
    end

    load_open_shift
    render :new, status: :unprocessable_content
  end

  private
    def sign_out_after_closing
      terminate_session
      session[:closed_shift_id] = @shift_closing.id
    end

    def require_authentication_unless_just_closed
      return if authenticated?

      closing = FechamentoDeTurno.find_by(id: session[:closed_shift_id])
      just_closed = closing && closing.id.to_s == params[:id]
      just_closed ? @shift_closing = closing : request_authentication
    end

    # O próprio usuário; o admin escolhe qualquer um. Operador não escolhe.
    def shift_operator
      return current_user unless current_user.admin? && params[:user_id].present?

      Usuario.find(params[:user_id])
    end

    def created_notice
      if @shift_closing.closed_by_other?
        t("fechamentos_de_turno.created_for", name: @shift_closing.user.name)
      else
        t("fechamentos_de_turno.created")
      end
    end

    def set_shift_closing
      return if @shift_closing # recém-fechado, já sem login

      @shift_closing = FechamentoDeTurno.find(params.expect(:id))
      unless current_user.admin? || @shift_closing.user == current_user
        redirect_to fechamentos_de_turno_path, alert: t("authorization.admin_only")
      end
    end

    def load_open_shift
      @operators = Usuario.ordered if current_user.admin?
      @receipts = receipts = @shift_closing.receipts
      @counts = { parking: receipts.tickets.count, monthly: receipts.monthly_payments.count,
                 other: receipts.other_receipts.count }
    end

    def parse_date(value)
      Date.iso8601(value) if value.present?
    rescue Date::Error
      nil
    end
end
