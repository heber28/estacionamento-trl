# Saída de veículo: confirmação do valor e registro do pagamento.
class CheckoutsController < ApplicationController
  include MoneyParams

  # Tempo máximo entre mostrar o valor e confirmar a saída
  CONFIRMATION_WINDOW = 10.minutes

  before_action :set_ticket
  before_action :ensure_parked
  before_action :set_agreement

  # Ticket perdido: a saída é o horário informado no cadastro (`saida`)
  def new
    @exited_at = (Time.zone.at(params[:saida].to_i) if @ticket.lost? && params[:saida].present?) || Time.current
  end

  def create
    @exited_at = Time.zone.at(params[:exited_at].to_i)

    if @ticket.lost?
      if (error = @ticket.manual_exit_error(@exited_at, user: current_user))
        @exited_at = Time.current
        flash.now[:alert] = "#{t("lost_tickets.exit_errors.#{error}")} #{t("checkouts.lost_now")}"
        return render :new, status: :unprocessable_content
      end
    elsif !confirmation_time_valid?(@exited_at)
      @exited_at = Time.current
      flash.now[:alert] = t("checkouts.expired")
      return render :new, status: :unprocessable_content
    end

    if @ticket.monthly? ? check_out_monthly : check_out_paying
      redirect_to @ticket, notice: t("checkouts.created", number: @ticket.number)
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    # Mensalista: sai sem cobrança
    def check_out_monthly
      @ticket.check_out(at: @exited_at, user: current_user)
    end

    def check_out_paying
      payments = payments_from_params
      cash_tendered = parse_money(params[:cash_tendered])
      @ticket.errors.add(:base, :invalid_tendered) if cash_tendered == :invalid
      return false if @ticket.errors.any?

      @ticket.check_out(at: @exited_at, payments: payments, cash_tendered: cash_tendered, user: current_user,
                        discount_reason: params[:discount_reason], agreement: @agreement)
    end

    def set_ticket
      @ticket = Ticket.find(params.expect(:ticket_id))
    end

    def ensure_parked
      redirect_to @ticket, alert: t("checkouts.already_checked_out") if @ticket.checked_out?
    end

    # Convênio escolhido na saída. Na tela só aparecem os ativos; um inativo
    # enviado na confirmação é recusado pela validação do ticket.
    def set_agreement
      return if params[:agreement_id].blank? || @ticket.monthly?

      scope = action_name == "new" ? Agreement.active : Agreement
      @agreement = scope.find_by(id: params[:agreement_id])
    end

    # Valor recebido em cada forma: { "cash" => 10, "pix" => 5 }. Formas em
    # branco ficam de fora; um valor ilegível vira erro no ticket.
    def payments_from_params
      values = params.fetch(:payments, {}).permit(*Payment.payment_methods.keys).to_h
      values.each_with_object({}) do |(method, text), payments|
        value = parse_money(text)
        if value == :invalid
          @ticket.errors.add(:base, :invalid_payment_amount, method: Payment.human_payment_method(method))
        elsif value
          payments[method] = value
        end
      end
    end

    def confirmation_time_valid?(at)
      at >= @ticket.entered_at && at <= Time.current && at >= CONFIRMATION_WINDOW.ago
    end
end
