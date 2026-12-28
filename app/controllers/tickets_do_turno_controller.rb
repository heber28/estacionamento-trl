# Correção dos tickets de um turno, aberto ou fechado: o admin inclui um
# ticket, altera o pagamento ou apaga. Tudo fica registrado em CorrecaoDeTurno.
class TicketsDoTurnoController < ApplicationController
  include PaymentParams

  before_action :require_admin
  before_action :set_shift, only: %i[ new create ]
  before_action :set_ticket, only: %i[ edit update destroy ]

  # Primeiro os horários; com eles válidos, mostra o valor devido e o pagamento
  def new
    if params[:exited_at].present?
      @ready = prepare_ticket
    else
      @ticket = Ticket.new
    end
  end

  def create
    @ready = prepare_ticket
    if @ready && include_ticket
      redirect_to shift_path_for(@shift.user, @ticket.exited_at), notice: t("tickets_do_turno.included", number: @ticket.number)
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    payment = payment_from_params
    if @ticket.errors.empty? &&
        CorrecaoDeTurno.change_payment(@ticket, admin: current_user, reason: params[:reason], **payment)
      redirect_to shift_path_for(@ticket.exit_user, @ticket.exited_at), notice: t("tickets_do_turno.updated", number: @ticket.number)
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if CorrecaoDeTurno.remove_ticket(@ticket, admin: current_user, reason: params[:reason])
      redirect_to shift_path_for(@ticket.exit_user, @ticket.exited_at), status: :see_other,
        notice: t("tickets_do_turno.removed", number: @ticket.number)
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    # Um fechamento (?shift_closing_id=) ou o turno em aberto de um operador (?user_id=)
    def set_shift
      @shift = if params[:shift_closing_id].present?
        FechamentoDeTurno.find(params[:shift_closing_id])
      else
        FechamentoDeTurno.open_for(Usuario.find(params.expect(:user_id)))
      end
    end

    def set_ticket
      @ticket = Ticket.find(params.expect(:id))
      redirect_to @ticket, alert: t("tickets_do_turno.parked") if @ticket.parked?
    end

    # Monta @ticket e @exited_at; retorna se dá para seguir para o pagamento.
    # Com número, usa o ticket que ficou no pátio; sem, cria um novo.
    def prepare_ticket
      @exited_at = parse_time(params[:exited_at])
      entered_at = parse_time(params[:entered_at])
      error = nil

      if params[:number].present?
        @ticket = Ticket.find_by_number(params[:number])
        error = :not_parked unless @ticket&.parked?
        @ticket = Ticket.new if error
      else
        @ticket = Ticket.new(entry_user: current_user, entered_at: entered_at)
        error = :entry_blank if entered_at.nil?
      end

      error ||= exit_error
      if error
        @ticket.errors.add(:base, t("tickets_do_turno.errors.#{error}"))
        false
      else
        @ticket.valid?
      end
    end

    def exit_error
      if @exited_at.nil? then :exit_blank
      elsif @exited_at < @ticket.entered_at then :before_entry
      elsif !@shift.covers_time?(@exited_at) then :outside_shift
      end
    end

    def include_ticket
      payment = payment_from_params
      @ticket.errors.empty? && CorrecaoDeTurno.include_ticket(@ticket, operator: @shift.user, at: @exited_at,
        admin: current_user, reason: params[:reason], **payment)
    end

    def payment_from_params
      { payments: payments_from_params, cash_tendered: cash_tendered_from_params,
        discount_reason: params[:discount_reason] }
    end

    # Horário vindo de um campo datetime-local ("2026-12-14T10:30")
    def parse_time(value)
      Time.zone.parse(value.to_s) if value.present?
    rescue ArgumentError
      nil
    end
end
