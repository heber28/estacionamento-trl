# Mensalista: cliente que paga um valor fixo por mês para estacionar.
class MonthlyCustomer < ApplicationRecord
  CODE_PADDING = 4

  has_many :tickets, dependent: :restrict_with_error
  has_many :vehicles, -> { order(:plate) }, class_name: "MonthlyVehicle",
    dependent: :destroy, inverse_of: :monthly_customer
  accepts_nested_attributes_for :vehicles, allow_destroy: true,
    reject_if: ->(attrs) { attrs[:plate].blank? && attrs[:description].blank? }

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
  validate :must_have_a_vehicle
  validate :plates_must_not_repeat

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(active: :desc, name: :asc) }

  # Código digitado na entrada: "0007-4", "7-4" ou "00074".
  def self.find_by_code(value)
    id = CheckDigit.parse(value, padding: CODE_PADDING)
    find_by(id: id) if id
  end

  # Código do mensalista, com dígito verificador: "0007-4".
  def code
    CheckDigit.format(id, padding: CODE_PADDING) if id
  end

  def parked_ticket
    tickets.parked.first
  end

  private
    def cpf_must_be_valid
      errors.add(:cpf, :invalid) if cpf.present? && !Cpf.valid?(cpf)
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
