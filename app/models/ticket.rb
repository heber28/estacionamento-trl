class Ticket < ApplicationRecord
  belongs_to :price_table, optional: true # presença validada em price_table_present
  belongs_to :entry_user, class_name: "User", optional: true
  belongs_to :exit_user, class_name: "User", optional: true
  belongs_to :agreement, optional: true

  enum :payment_method, { cash: 0, debit: 1, credit: 2, pix: 3 }, validate: { allow_nil: true }

  before_validation :set_entry_defaults, on: :create

  validates :entered_at, presence: true
  validates :entry_user, presence: true, on: :create
  validate :price_table_present

  with_options if: :checked_out? do
    validates :exit_user, presence: true
    validates :amount_due, numericality: { greater_than_or_equal_to: 0 }
    validates :amount, numericality: { greater_than_or_equal_to: 0 }
    validate :amount_not_above_due
    validates :payment_method, presence: true, if: -> { amount.to_d.positive? }
    validates :discount_reason, presence: true, length: { maximum: 255 }, if: :discounted?
    validate :exit_after_entry
    validate :agreement_active, if: :will_save_change_to_agreement_id?
  end

  scope :parked, -> { where(exited_at: nil) }
  scope :checked_out, -> { where.not(exited_at: nil) }
  scope :exited_on, ->(date) { checked_out.where(exited_at: date.in_time_zone.all_day) }
  scope :discounted, -> { where("amount < amount_due") }

  def self.payment_method_options
    payment_methods.keys.map { |key| [ human_payment_method(key), key ] }
  end

  def self.human_payment_method(key)
    I18n.t("activerecord.attributes.ticket.payment_methods.#{key}")
  end

  # Converte o número digitado em id, conferindo o dígito verificador.
  # Aceita "000142-8", "142-8" (com hífen) ou "0001428" (sem hífen, mas
  # completo como impresso). Sem hífen exige 7+ dígitos para que um número
  # digitado sem o dígito ("000142") não seja lido como outro ticket.
  # Retorna nil se o formato ou o dígito estiverem errados.
  def self.id_from_number(value)
    value = value.to_s.strip
    if (match = value.match(/\A(\d{1,9})\s*-\s*(\d)\z/))
      body, check = match[1], match[2]
    elsif value.match?(/\A\d{7,10}\z/)
      body, check = value[0...-1], value[-1]
    else
      return
    end
    return unless CheckDigit.valid?(body + check)

    id = body.to_i
    id if id.positive?
  end

  def self.find_by_number(value)
    id = id_from_number(value)
    find_by(id: id) if id
  end

  def human_payment_method
    self.class.human_payment_method(payment_method) if payment_method
  end

  def parked?
    exited_at.nil?
  end

  def checked_out?
    !parked?
  end

  # Número impresso no ticket e usado para dar a saída: "000142-7".
  def number
    "#{format("%06d", id)}-#{CheckDigit.compute(id)}" if id
  end

  # Permanência em minutos (fracionada) até `at`, ou até a saída.
  def duration_minutes(at = exited_at || Time.current)
    [ (at - entered_at) / 60.0, 0 ].max
  end

  # Minutos cobrados: a permanência menos o tempo abonado pelo convênio.
  # A tabela (tolerância inclusive) é aplicada sobre o que sobra.
  def billable_minutes(at = exited_at || Time.current, free_minutes: agreement_free_minutes)
    [ duration_minutes(at) - free_minutes.to_i, 0 ].max
  end

  def amount_at(at = Time.current, agreement: nil)
    price_table.price_for(billable_minutes(at, free_minutes: agreement&.free_minutes))
  end

  # Registra a saída. O valor devido é calculado para o horário `at`
  # (o mesmo mostrado ao operador na confirmação). `amount_paid` permite
  # receber menos que o devido, exigindo `discount_reason`. Com `agreement`,
  # o tempo abonado pelo convênio é descontado antes de calcular o valor.
  def check_out(at:, payment_method:, user:, amount_paid: nil, discount_reason: nil, agreement: nil)
    return false if checked_out?

    self.exited_at = at
    self.agreement = agreement
    self.agreement_free_minutes = agreement&.free_minutes
    self.amount_due = amount_at(at, agreement: agreement)
    self.amount = amount_paid.nil? ? amount_due : amount_paid
    self.payment_method = payment_method.presence
    self.discount_reason = discounted? ? discount_reason.to_s.strip.presence : nil
    self.exit_user = user
    save
  end

  def discount
    return 0 unless amount && amount_due

    amount_due - amount
  end

  def discounted?
    discount.positive?
  end

  private
    def set_entry_defaults
      self.entered_at ||= Time.current
      self.price_table ||= PriceTable.current
    end

    def price_table_present
      errors.add(:base, :no_active_price_table) if price_table.nil?
    end

    def amount_not_above_due
      errors.add(:amount, :above_due) if amount && amount_due && amount > amount_due
    end

    def agreement_active
      errors.add(:agreement, :inactive) if agreement && !agreement.active?
    end

    def exit_after_entry
      errors.add(:exited_at, :before_entry) if exited_at && entered_at && exited_at < entered_at
    end
end
