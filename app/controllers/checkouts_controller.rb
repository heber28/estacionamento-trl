# Saída de veículo: confirmação do valor e registro do pagamento.
class CheckoutsController < ApplicationController
  # Tempo máximo entre mostrar o valor e confirmar a saída
  CONFIRMATION_WINDOW = 10.minutes

  before_action :set_ticket
  before_action :ensure_parked

  def new
    @exited_at = Time.current
  end

  def create
    @exited_at = Time.zone.at(params[:exited_at].to_i)

    unless confirmation_time_valid?(@exited_at)
      @exited_at = Time.current
      flash.now[:alert] = t("checkouts.expired")
      return render :new, status: :unprocessable_content
    end

    if @ticket.check_out(at: @exited_at, payment_method: params[:payment_method], user: current_user)
      redirect_to @ticket, notice: t("checkouts.created", number: @ticket.number)
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def set_ticket
      @ticket = Ticket.find(params.expect(:ticket_id))
    end

    def ensure_parked
      redirect_to @ticket, alert: t("checkouts.already_checked_out") if @ticket.checked_out?
    end

    def confirmation_time_valid?(at)
      at >= @ticket.entered_at && at <= Time.current && at >= CONFIRMATION_WINDOW.ago
    end
end
