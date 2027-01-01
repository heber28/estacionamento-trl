# Depósito no banco do dinheiro de um ou mais turnos fechados. Um turno entra
# inteiro num único depósito; se o valor depositado for outro, a diferença
# aparece no depósito. Excluir o depósito devolve os turnos para "a depositar".
class DepositoBancario < ApplicationRecord
  self.table_name = "depositos_bancarios"

  alias_attribute :user_id, :usuario_id
  alias_attribute :amount, :valor
  alias_attribute :deposited_on, :depositado_em
  alias_attribute :notes, :observacoes

  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # quem registrou
  has_many :shift_closings, class_name: "FechamentoDeTurno", foreign_key: :deposito_bancario_id,
           inverse_of: :bank_deposit, dependent: :nullify

  validates :amount, numericality: { greater_than: 0, less_than: 100_000_000 }
  validates :deposited_on, presence: true
  validates :notes, length: { maximum: 500 }
  validate :has_shift_closings, on: :create
  validate :deposited_after_closings, on: :create

  scope :deposited_in_month, ->(date) { where(deposited_on: date.all_month) }
  scope :recent_first, -> { order(deposited_on: :desc, id: :desc) }

  # Salva o depósito com os turnos escolhidos. Lê os turnos dentro da transação,
  # para o mesmo dinheiro não entrar em dois depósitos.
  def register(shift_closing_ids)
    ids = Array(shift_closing_ids).compact_blank.map(&:to_s).uniq

    transaction do
      self.shift_closings = FechamentoDeTurno.to_deposit.where(id: ids).to_a
      if shift_closings.size == ids.size
        save
      else
        errors.add(:base, :already_deposited)
        false
      end
    end
  end

  # Soma do dinheiro dos turnos incluídos
  def shifts_cash
    shift_closings.sum(&:cash_to_deposit)
  end

  # Positiva: depositado a mais. Negativa: depositado a menos.
  def difference
    amount - shifts_cash
  end

  private
    def has_shift_closings
      errors.add(:base, :no_shift_closings) if shift_closings.empty?
    end

    def deposited_after_closings
      return if deposited_on.nil?

      if deposited_on > Date.current
        errors.add(:deposited_on, :in_future)
      elsif shift_closings.any? { |closing| closing.closed_at.to_date > deposited_on }
        errors.add(:deposited_on, :before_closing)
      end
    end
end
