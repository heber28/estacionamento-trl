class TicketsController < ApplicationController
  before_action :set_ticket, only: %i[ show destroy ]
  before_action :require_admin, only: :destroy

  # Pátio: saída por número e veículos estacionados
  def index
    load_parked
  end

  def show
    @entry_mode = params[:entrada].present? && @ticket.parked?
    # Só imprime automaticamente logo após a emissão (o flash vale uma vez)
    @auto_print = @entry_mode && flash[:auto_print].present?
  end

  # Tela de entrada
  def new
    @ticket = Ticket.new
    load_entry_info
  end

  # Entrada: emite um novo ticket e abre para impressão
  def create
    @ticket = Ticket.new(entry_user: current_user)

    if @ticket.save
      flash[:auto_print] = true
      redirect_to ticket_path(@ticket, entrada: 1), notice: t("tickets.created", number: @ticket.number)
    else
      load_entry_info
      render :new, status: :unprocessable_content
    end
  end

  # Saída: localiza o ticket pelo número digitado
  def lookup
    id = Ticket.id_from_number(params[:number])
    ticket = Ticket.find_by(id: id) if id

    if id.nil?
      redirect_to tickets_path, alert: t("tickets.invalid_number", number: params[:number])
    elsif ticket.nil?
      redirect_to tickets_path, alert: t("tickets.not_found", number: params[:number])
    elsif ticket.checked_out?
      redirect_to ticket, alert: t("checkouts.already_checked_out")
    else
      redirect_to new_ticket_checkout_path(ticket)
    end
  end

  # Cancela um ticket emitido por engano (só enquanto estiver no pátio)
  def destroy
    if @ticket.parked?
      @ticket.destroy!
      redirect_to tickets_path, notice: t("tickets.destroyed", number: @ticket.number), status: :see_other
    else
      redirect_to @ticket, alert: t("tickets.cannot_destroy"), status: :see_other
    end
  end

  # Saídas de um dia
  def history
    @date = parse_date(params[:date]) || Date.current
    @operators = User.ordered
    @operator = @operators.find { |user| user.id.to_s == params[:user_id].to_s }
    @tickets = Ticket.exited_on(@date).includes(:price_table, :entry_user, :exit_user, :agreement).order(exited_at: :desc)
    @tickets = @tickets.where(exit_user: @operator) if @operator
    @totals_by_payment = @tickets.group(:payment_method).sum(:amount)
    @total_due = @tickets.sum(:amount_due)
    @discounted_count = @tickets.discounted.count
  end

  private
    def set_ticket
      @ticket = Ticket.includes(:entry_user, :exit_user).find(params.expect(:id))
    end

    def load_entry_info
      @price_table = PriceTable.current
      @parked_count = Ticket.parked.count
      @last_ticket = current_user.entry_tickets.order(id: :desc).first
    end

    def load_parked
      @parked = Ticket.parked.includes(:price_table).order(:entered_at)
    end

    def parse_date(value)
      Date.iso8601(value) if value.present?
    rescue Date::Error
      nil
    end
end
