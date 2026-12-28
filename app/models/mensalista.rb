# Mensalista: cliente que paga um valor fixo por mês para estacionar.
class Mensalista < ApplicationRecord
  self.table_name = "mensalistas"

  alias_attribute :name, :nome
  alias_attribute :phone, :telefone
  alias_attribute :monthly_fee, :valor_mensalidade
  alias_attribute :due_day, :dia_vencimento
  alias_attribute :notes, :observacoes
  alias_attribute :active, :ativo
  alias_attribute :started_on, :data_inicio

  CODE_PADDING = 4

  has_many :tickets, foreign_key: :mensalista_id, dependent: :restrict_with_error
  has_many :payments, -> { order(:reference_month) }, class_name: "PagamentoMensalista", foreign_key: :mensalista_id,
    dependent: :restrict_with_error, inverse_of: :monthly_customer
  has_many :vehicles, -> { order(:plate) }, class_name: "VeiculoMensalista", foreign_key: :mensalista_id,
    dependent: :destroy, inverse_of: :monthly_customer
  accepts_nested_attributes_for :vehicles, allow_destroy: true,
    reject_if: ->(attrs) { attrs[:plate].blank? && attrs[:description].blank? }

  attribute :started_on, :date, default: -> { Date.current }

  normalizes :name, with: ->(name) { name.squish }
  normalizes :cpf, with: ->(cpf) { Cpf.normalize(cpf).presence }
  normalizes :phone, with: ->(phone) { phone.squish.presence }
  normalizes :notes, with: ->(notes) { notes.strip.presence }

  validates :name, presence: true, length: { maximum: 100 }
  validates :cpf, uniqueness: true, allow_nil: true
  validate :cpf_must_be_valid
  validates :phone, length: { maximum: 30 }
  validates :monthly_fee, numericality: { greater_than: 0 }
  validates :due_day, numericality: { only_integer: true, in: 1..31 }
  validates :started_on, presence: true
  validate :started_on_locked_after_payments
  validate :must_have_a_vehicle
  validate :plates_must_not_repeat

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(active: :desc, name: :asc) }

  # Código digitado na entrada: "0007" ou "7".
  def self.find_by_code(value)
    value = value.to_s.strip
    find_by(id: value.to_i) if value.match?(/\A\d{1,9}\z/)
  end

  # Código do mensalista, sem dígito verificador: "0007".
  def code
    id.to_s.rjust(CODE_PADDING, "0") if id
  end

  # Busca pelo nome sem diferenciar maiúsculas e acentos: cada palavra
  # digitada precisa aparecer no nome ("jose sil" acha "José da Silva").
  def name_matches?(query)
    words = self.class.search_key(query).split
    name_key = self.class.search_key(name)
    words.all? { |word| name_key.include?(word) }
  end

  def self.search_key(text)
    ActiveSupport::Inflector.transliterate(text.to_s).downcase
  end

  def parked_ticket
    tickets.parked.first
  end

  # Último mês pago (primeiro dia do mês), ou nil se nunca pagou.
  # Os meses pagos são sempre seguidos, a partir do mês de início.
  def last_paid_month
    payments.loaded? ? payments.map(&:reference_month).max : payments.maximum(:reference_month)
  end

  # Mês da próxima mensalidade a receber.
  def next_month_to_pay
    last_paid_month&.next_month || started_on.beginning_of_month
  end

  # Vencimento da mensalidade de `month`. Dia 31 em mês de 30 dias vence no dia 30.
  def due_date_for(month)
    month.change(day: [ due_day, month.end_of_month.day ].min)
  end

  def next_due_date
    due_date_for(next_month_to_pay)
  end

  def overdue?(today = Date.current)
    active? && today > next_due_date
  end

  # Mensalidades vencidas e não pagas até `today`.
  def overdue_months(today = Date.current)
    months = []
    month = next_month_to_pay
    while today > due_date_for(month)
      months << month
      month = month.next_month
    end
    months
  end

  # Registra o recebimento da próxima mensalidade em aberto.
  def receive_payment(amount:, payment_method:, user:, at: Time.current)
    payments.create(reference_month: next_month_to_pay, amount: amount, payment_method: payment_method,
                    user: user, paid_at: at)
  end

  private
    def cpf_must_be_valid
      errors.add(:cpf, :invalid) if cpf.present? && !Cpf.valid?(cpf)
    end

    def started_on_locked_after_payments
      errors.add(:started_on, :locked) if persisted? && will_save_change_to_started_on? && payments.exists?
    end

    def kept_vehicles
      vehicles.reject(&:marked_for_destruction?)
    end

    def must_have_a_vehicle
      errors.add(:vehicles, :blank_vehicles) if kept_vehicles.empty?
    end

    def plates_must_not_repeat
      plates = kept_vehicles.map(&:plate).compact_blank
      errors.add(:vehicles, :repeated_plate) if plates.uniq.size < plates.size
    end
end
