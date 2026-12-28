# Ticket perdido: o cliente não tem o ticket para apresentar na saída. O
# operador cadastra um ticket com a entrada informada pelo cliente e o horário
# de saída, e segue para a tela de saída, que cobra por esse período.
class TicketsPerdidosController < ApplicationController
  def new
    @ticket = Ticket.new(lost: true)
    @exited_at = Time.current
  end

  def create
    @ticket = Ticket.new(lost: true, entry_user: current_user, entered_at: parse_time(params[:entered_at]))
    @exited_at = parse_time(params[:exited_at])

    valid = @ticket.valid?
    if (error = @ticket.manual_exit_error(@exited_at, user: current_user))
      @ticket.errors.add(:base, t("tickets_perdidos.exit_errors.#{error}"))
    end

    if valid && error.nil? && @ticket.save
      redirect_to new_ticket_saida_path(@ticket, saida: @exited_at.to_i),
                  notice: t("tickets_perdidos.created", number: @ticket.number)
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    # Horário vindo de um campo datetime-local ("2026-12-14T10:30")
    def parse_time(value)
      Time.zone.parse(value.to_s) if value.present?
    rescue ArgumentError
      nil
    end
end
