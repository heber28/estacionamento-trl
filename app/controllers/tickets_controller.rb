class TicketsController < ApplicationController
  # A entrada funciona sem login (ex.: terminal na cancela). Sem login, só dá
  # para ver o ticket que acabou de ser emitido, para imprimir.
  allow_unauthenticated_access only: %i[ new create show ]
  before_action :resume_session, only: %i[ new create show ]
  before_action :set_ticket, only: %i[ show destroy ]
  before_action :require_authentication_unless_just_issued, only: :show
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

  # Entrada: emite um novo ticket e abre para impressão. Com o código de um
  # mensalista, emite um ticket de mensalista (sem cobrança na saída).
  def create
    @ticket = Ticket.new(entry_user: current_user)
    @monthly_customer_code = params[:monthly_customer_code].to_s.strip

    if @monthly_customer_code.present?
      @ticket.monthly_customer = Mensalista.find_by_code(@monthly_customer_code)
      @ticket.errors.add(:base, :monthly_customer_not_found, code: @monthly_customer_code) unless @ticket.monthly?
    end

    if @ticket.errors.empty? && @ticket.save
      session[:issued_ticket_id] = @ticket.id
      flash[:auto_print] = true
      flash[:alert] = overdue_alert(@ticket.monthly_customer) if @ticket.monthly_customer&.overdue?
      redirect_to ticket_path(@ticket, entrada: 1), notice: created_notice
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
      redirect_to ticket, alert: t("saidas.already_checked_out")
    else
      redirect_to new_ticket_saida_path(ticket)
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
    @operators = Usuario.ordered
    @operator = @operators.find { |user| user.id.to_s == params[:user_id].to_s }
    exits = Ticket.exited_on(@date)
    exits = exits.where(exit_user: @operator) if @operator
    @tickets = exits.includes(:price_table, :entry_user, :exit_user, :agreement, :payments, :monthly_customer).order(exited_at: :desc)
    # Totais sobre `exits`, sem includes: com eles o Rails faria JOIN com
    # payments e contaria duas vezes os tickets pagos em mais de uma forma.
    @totals_by_payment = Pagamento.where(ticket: exits.select(:id)).group(:payment_method).sum(:amount)
    @total_received = exits.sum(:amount)
    @total_due = exits.sum(:amount_due)
    @discounted_count = exits.discounted.count

    monthly_payments = PagamentoMensalista.paid_on(@date)
    monthly_payments = monthly_payments.where(user: @operator) if @operator
    @monthly_payments = monthly_payments.includes(:monthly_customer, :user).order(paid_at: :desc)

    other_receipts = OutroRecebimento.received_on(@date)
    other_receipts = other_receipts.where(user: @operator) if @operator
    @other_receipts = other_receipts.includes(:user).order(received_at: :desc)
    @last_closed_at = FechamentoDeTurno.last_closed_at_by_user
  end

  private
    def require_authentication_unless_just_issued
      return if authenticated?

      request_authentication unless params[:entrada].present? && @ticket.id == session[:issued_ticket_id]
    end

    def set_ticket
      @ticket = Ticket.includes(:entry_user, :exit_user, :payments, :monthly_customer).find(params.expect(:id))
    end

    def created_notice
      if @ticket.monthly?
        t("tickets.created_monthly", number: @ticket.number, name: @ticket.monthly_customer.name)
      else
        t("tickets.created", number: @ticket.number)
      end
    end

    def overdue_alert(customer)
      t("mensalistas.overdue_alert", name: customer.name, date: l(customer.next_due_date),
        count: customer.overdue_months.size)
    end

    def load_entry_info
      @price_table = TabelaDePreco.current
      @parked_count = Ticket.parked.count
      @last_ticket = if current_user
        current_user.entry_tickets.order(id: :desc).first
      elsif session[:issued_ticket_id]
        Ticket.find_by(id: session[:issued_ticket_id])
      end
    end

    def load_parked
      @parked = Ticket.parked.includes(:price_table, :monthly_customer).order(:entered_at)
    end

    def parse_date(value)
      Date.iso8601(value) if value.present?
    rescue Date::Error
      nil
    end
end
