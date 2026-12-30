class Ticket < ApplicationRecord
  alias_attribute :price_table_id, :tabela_de_preco_id
  alias_attribute :entered_at, :entrada_em
  alias_attribute :exited_at, :saida_em
  alias_attribute :amount, :valor
  alias_attribute :amount_due, :valor_devido
  alias_attribute :entry_user_id, :usuario_entrada_id
  alias_attribute :exit_user_id, :usuario_saida_id
  alias_attribute :discount_reason, :motivo_desconto
  alias_attribute :agreement_id, :convenio_id
  alias_attribute :agreement_free_minutes, :minutos_abonados
  alias_attribute :agreement_value, :valor_abono
  alias_attribute :monthly_customer_id, :mensalista_id
  alias_attribute :lost, :perdido

  NUMBER_PADDING = 6
  # Diferença entre a entrada e o cadastro a partir da qual o ticket foi lançado depois
  ISSUED_LATER_AFTER = 1.minute
  # Parte do valor normal que vale o tempo abonado por um convênio
  AGREEMENT_VALUE_RATE = BigDecimal("0.30")

  belongs_to :price_table, class_name: "TabelaDePreco", foreign_key: :tabela_de_preco_id, optional: true # presença validada em price_table_present
  belongs_to :entry_user, foreign_key: :usuario_entrada_id, class_name: "Usuario", optional: true # nulo: ticket antigo, de quando a entrada não exigia login
  belongs_to :exit_user, foreign_key: :usuario_saida_id, class_name: "Usuario", optional: true
  belongs_to :agreement, class_name: "Convenio", foreign_key: :convenio_id, optional: true
  belongs_to :monthly_customer, class_name: "Mensalista", foreign_key: :mensalista_id, optional: true
  has_many :payments, -> { order(:payment_method) }, class_name: "Pagamento", dependent: :destroy, inverse_of: :ticket,
                      validate: false # validados em payments_valid, com mensagens melhores

  before_validation :set_entry_defaults, on: :create

  validates :entered_at, presence: true
  validate :price_table_present
  validate :monthly_customer_can_enter, on: :create, if: :monthly?
  validate :lost_entry_not_in_future, on: :create, if: :lost?

  with_options if: :checked_out? do
    validates :exit_user, presence: true
    validates :amount_due, numericality: { greater_than_or_equal_to: 0 }
    validates :amount, numericality: { greater_than_or_equal_to: 0 }
    validate :amount_not_above_due
    validates :discount_reason, presence: true, length: { maximum: 255 }, if: :discounted?
    validate :exit_after_entry
    validate :agreement_active, if: :will_save_change_to_agreement_id?
    validate :payments_valid
    validate :monthly_without_charges, if: :monthly?
  end

  scope :parked, -> { where(exited_at: nil) }
  scope :checked_out, -> { where.not(exited_at: nil) }
  scope :exited_on, ->(date) { checked_out.where(exited_at: date.in_time_zone.all_day) }
  scope :discounted, -> { where(arel_table[:amount].lt(arel_table[:amount_due])) }

  # Converte o número digitado em id, conferindo o dígito verificador.
  # Aceita "000142-8", "142-8" (com hífen) ou "0001428" (sem hífen, mas
  # completo como impresso). Sem hífen exige 7+ dígitos para que um número
  # digitado sem o dígito ("000142") não seja lido como outro ticket.
  # Retorna nil se o formato ou o dígito estiverem errados.
  def self.id_from_number(value)
    DigitoVerificador.parse(value, padding: NUMBER_PADDING)
  end

  def self.format_number(id)
    DigitoVerificador.format(id, padding: NUMBER_PADDING)
  end

  def self.find_by_number(value)
    id = id_from_number(value)
    find_by(id: id) if id
  end

  def parked?
    exited_at.nil?
  end

  def checked_out?
    !parked?
  end

  # Lançado depois da entrada, com o horário informado à mão: ticket perdido ou
  # incluído no turno por um admin. Na emissão normal os dois horários coincidem.
  def issued_later?
    persisted? && created_at - entered_at >= ISSUED_LATER_AFTER
  end

  # Ticket de mensalista: a permanência não é cobrada.
  def monthly?
    monthly_customer_id.present?
  end

  # Saiu com um convênio sem limite: não há minutos abonados gravados, porque
  # toda a permanência foi abonada.
  def agreement_unlimited?
    agreement_id.present? && agreement_free_minutes.nil?
  end

  # Número impresso no ticket e usado para dar a saída: "000142-7".
  def number
    self.class.format_number(id) if id
  end

  # Número sem o hífen, para o código de barras ("000142-8" -> "0001428").
  # A saída aceita o número assim, como se fosse digitado pelo leitor.
  def barcode_digits
    number&.delete("-")
  end

  # Permanência em minutos (fracionada) até `at`, ou até a saída.
  def duration_minutes(at = exited_at || Time.current)
    [ (at - entered_at) / 60.0, 0 ].max
  end

  # Minutos cobrados: a permanência menos o tempo abonado pelo convênio.
  # A tabela (tolerância inclusive) é aplicada sobre o que sobra.
  def billable_minutes(at = exited_at || Time.current, free_minutes: agreement_free_minutes)
    return 0 if agreement_unlimited?

    [ duration_minutes(at) - free_minutes.to_i, 0 ].max
  end

  # Minutos da permanência efetivamente abonados pelo convênio: nunca mais do
  # que o veículo ficou.
  def agreement_used_minutes
    return 0 unless agreement_id

    agreement_unlimited? ? duration_minutes : [ duration_minutes, agreement_free_minutes ].min
  end

  def amount_at(at = Time.current, agreement: nil)
    return 0.to_d if monthly? || agreement&.unlimited?

    price_table.price_for(billable_minutes(at, free_minutes: agreement&.free_minutes))
  end

  # Registra a saída. O valor devido é calculado para o horário `at`
  # (o mesmo mostrado ao operador na confirmação). `payments` traz o valor
  # recebido em cada forma, ex.: { "cash" => 10, "pix" => 5 }; formas sem
  # valor são ignoradas. `cash_tendered` é o valor entregue em dinheiro pelo
  # cliente, para registrar o troco. Receber menos que o devido exige
  # `discount_reason`. Com `agreement`, o tempo abonado pelo convênio é
  # descontado antes de calcular o valor (sem limite, nada é cobrado), e o valor
  # do abono fica gravado: mudanças na tabela de preços não o alteram. Mensalistas saem sem cobrança:
  # não aceitam convênio nem pagamentos.
  def check_out(at:, user:, payments: {}, cash_tendered: nil, discount_reason: nil, agreement: nil)
    return false if checked_out?

    self.exited_at = at
    self.agreement = agreement
    self.agreement_free_minutes = agreement&.free_minutes
    self.agreement_value = (calculate_agreement_value if agreement)
    self.amount_due = amount_at(at, agreement: agreement)
    assign_payments(payments, cash_tendered: cash_tendered, discount_reason: discount_reason)
    self.exit_user = user
    save
  end

  # Troca o pagamento de um ticket já finalizado; o valor devido não muda.
  # Use por CorrecaoDeTurno, que registra a alteração e recalcula o turno.
  def correct_payments(payments: {}, cash_tendered: nil, discount_reason: nil)
    return false unless checked_out?

    transaction(requires_new: true) do
      self.payments.destroy_all
      assign_payments(payments, cash_tendered: cash_tendered, discount_reason: discount_reason)
      save || raise(ActiveRecord::Rollback)
    end || false
  end

  # Saída informada à mão (ticket perdido). Retorna o motivo da recusa, ou
  # nil se o horário serve: não pode ser futuro, anterior à entrada, nem cair
  # num turno do operador que já foi fechado (o recebimento ficaria de fora).
  def manual_exit_error(at, user:)
    if at.nil?
      :blank
    elsif at > Time.current
      :in_future
    elsif entered_at && at < entered_at
      :before_entry
    elsif FechamentoDeTurno.covers?(user, at)
      :shift_closed
    end
  end

  def discount
    return 0 unless amount && amount_due

    amount_due - amount
  end

  def discounted?
    discount.positive?
  end

  private
    # Valor do tempo abonado: 30% do que a tabela do ticket cobraria por ele.
    def calculate_agreement_value
      (price_table.price_for(agreement_used_minutes) * AGREEMENT_VALUE_RATE).round(2)
    end

    def assign_payments(values, cash_tendered:, discount_reason:)
      values.each do |method, value|
        payments.build(payment_method: method.to_s, amount: value) unless value.nil? || value.zero?
      end
      self.amount = payments.sum { |payment| payment.amount.to_d }
      if cash_tendered
        cash = payments.find(&:cash?)
        cash ? cash.tendered = cash_tendered : errors_on_check_out << :tendered_without_cash
      end
      self.discount_reason = discounted? ? discount_reason.to_s.strip.presence : nil
    end

    def set_entry_defaults
      self.entered_at ||= Time.current
      self.price_table ||= TabelaDePreco.current
    end

    def price_table_present
      errors.add(:base, :no_active_price_table) if price_table.nil?
    end

    def amount_not_above_due
      errors.add(:amount, :above_due) if amount && amount_due && amount > amount_due
    end

    def errors_on_check_out
      @errors_on_check_out ||= []
    end

    def payments_valid
      errors_on_check_out.each { |error| errors.add(:base, error) }
      payments.each do |payment|
        next if payment.valid?

        label = Pagamento.payment_methods.key?(payment.payment_method) ? payment.human_payment_method : Pagamento.human_attribute_name(:payment_method)
        payment.errors.full_messages.each { |message| errors.add(:base, "#{label}: #{message}") }
      end
    end

    def monthly_customer_can_enter
      if !monthly_customer.active?
        errors.add(:base, :monthly_customer_inactive, name: monthly_customer.name)
      elsif (parked = monthly_customer.parked_ticket)
        errors.add(:base, :monthly_customer_parked, name: monthly_customer.name, number: parked.number)
      end
    end

    def monthly_without_charges
      errors.add(:base, :monthly_with_agreement) if agreement
      errors.add(:base, :monthly_with_payments) if payments.any?
    end

    def lost_entry_not_in_future
      errors.add(:entered_at, :in_future) if entered_at && entered_at > Time.current
    end

    def agreement_active
      errors.add(:agreement, :inactive) if agreement && !agreement.active?
    end

    def exit_after_entry
      errors.add(:exited_at, :before_entry) if exited_at && entered_at && exited_at < entered_at
    end
end
