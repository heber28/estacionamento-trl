# Saída de veículo: confirmação do valor e registro do pagamento.
class CheckoutsController < ApplicationController
  # Tempo máximo entre mostrar o valor e confirmar a saída
  CONFIRMATION_WINDOW = 10.minutes

  before_action :set_ticket
  before_action :ensure_parked
  before_action :set_agreement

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

    amount_paid = parse_money(params[:amount_paid])
    if amount_paid == :invalid
      @ticket.errors.add(:amount, :not_a_number)
      return render :new, status: :unprocessable_content
    end

    if @ticket.check_out(at: @exited_at, payment_method: params[:payment_method], user: current_user,
                         amount_paid: amount_paid, discount_reason: params[:discount_reason],
                         agreement: @agreement)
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

    # Convênio escolhido na saída. Na tela só aparecem os ativos; um inativo
    # enviado na confirmação é recusado pela validação do ticket.
    def set_agreement
      return if params[:agreement_id].blank?

      scope = action_name == "new" ? Agreement.active : Agreement
      @agreement = scope.find_by(id: params[:agreement_id])
    end

    # "15", "15,5", "15,50", "1.234,50", "R$ 15,00" ou "15.50" → BigDecimal.
    # Em branco → nil (cobra o valor devido). Formato inválido → :invalid.
    def parse_money(value)
      text = value.to_s.gsub(/R\$|\s/, "")
      return if text.empty?

      text = text.delete(".").tr(",", ".") if text.include?(",")
      return :invalid unless text.match?(/\A\d+(\.\d{1,2})?\z/)

      BigDecimal(text)
    end

    def confirmation_time_valid?(at)
      at >= @ticket.entered_at && at <= Time.current && at >= CONFIRMATION_WINDOW.ago
    end
end
