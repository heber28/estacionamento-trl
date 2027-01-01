# Depósito no banco do dinheiro de turnos fechados e de valores iniciais (do
# sistema anterior). Cada um entra inteiro num único depósito; se o valor
# depositado for outro, a diferença aparece no depósito. Excluir o depósito
# devolve tudo para "a depositar".
class DepositoBancario < ApplicationRecord
  self.table_name = "depositos_bancarios"

  alias_attribute :user_id, :usuario_id
  alias_attribute :amount, :valor
  alias_attribute :deposited_on, :depositado_em
  alias_attribute :notes, :observacoes

  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # quem registrou
  has_many :shift_closings, class_name: "FechamentoDeTurno", foreign_key: :deposito_bancario_id,
           inverse_of: :bank_deposit, dependent: :nullify
  has_many :initial_amounts, class_name: "ValorInicial", foreign_key: :deposito_bancario_id,
           inverse_of: :bank_deposit, dependent: :nullify

  validates :amount, numericality: { greater_than: 0, less_than: 100_000_000 }
  validates :deposited_on, presence: true
  validates :notes, length: { maximum: 500 }
  validate :has_items, on: :create
  validate :deposited_after_items, on: :create

  scope :deposited_in_month, ->(date) { where(deposited_on: date.all_month) }
  scope :recent_first, -> { order(deposited_on: :desc, id: :desc) }

  # Salva o depósito com os turnos e valores iniciais escolhidos. Lê os registros
  # dentro da transação, para o mesmo dinheiro não entrar em dois depósitos.
  def register(shift_closing_ids, initial_amount_ids = [])
    closing_ids, initial_ids = [ shift_closing_ids, initial_amount_ids ].map do |ids|
      Array(ids).compact_blank.map(&:to_s).uniq
    end

    transaction do
      self.shift_closings = FechamentoDeTurno.to_deposit.where(id: closing_ids).to_a
      self.initial_amounts = ValorInicial.to_deposit.where(id: initial_ids).to_a
      if shift_closings.size == closing_ids.size && initial_amounts.size == initial_ids.size
        save
      else
        errors.add(:base, :already_deposited)
        false
      end
    end
  end

  # Soma do dinheiro dos turnos e valores iniciais incluídos
  def included_cash
    shift_closings.sum(&:cash_to_deposit) + initial_amounts.sum(&:cash_to_deposit)
  end

  # Positiva: depositado a mais. Negativa: depositado a menos.
  def difference
    amount - included_cash
  end

  private
    def has_items
      errors.add(:base, :no_items) if shift_closings.empty? && initial_amounts.empty?
    end

    def deposited_after_items
      return if deposited_on.nil?

      if deposited_on > Date.current
        errors.add(:deposited_on, :in_future)
      elsif shift_closings.any? { |closing| closing.closed_at.to_date > deposited_on }
        errors.add(:deposited_on, :before_closing)
      elsif initial_amounts.any? { |initial| initial.dated_on > deposited_on }
        errors.add(:deposited_on, :before_initial_amount)
      end
    end
end
