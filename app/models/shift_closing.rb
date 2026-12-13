# Fechamento de turno: o operador informa o dinheiro contado e o sistema
# guarda o que ele recebeu desde o fechamento anterior, por forma de pagamento.
class ShiftClosing < ApplicationRecord
  belongs_to :user # operador dono do turno
  belongs_to :closed_by, class_name: "User" # quem fechou: o operador ou um admin

  validates :closed_at, presence: true
  validates :counted_cash, numericality: { greater_than_or_equal_to: 0 }
  validates :notes, length: { maximum: 500 }
  validate :closes_after_previous, on: :create

  before_validation :snapshot_receipts, on: :create

  scope :closed_on, ->(date) { where(closed_at: date.in_time_zone.all_day) }

  # Último fechamento do operador
  def self.last_for(user)
    where(user: user).order(closed_at: :desc).first
  end

  # O recebimento feito pelo operador nesse horário já entrou num fechamento?
  def self.covers?(user, time)
    where(user: user).where(closed_at: time..).exists?
  end

  # { user_id => horário do último fechamento }, para checar vários recebimentos
  def self.last_closed_at_by_user
    group(:user_id).maximum(:closed_at)
  end

  # Turno em aberto do operador: começa no fim do fechamento anterior
  def self.open_for(user, at: Time.current)
    new(user: user, opened_at: last_for(user)&.closed_at, closed_at: at)
  end

  def receipts
    ShiftReceipts.new(user, from: opened_at, to: closed_at)
  end

  def expected(method)
    public_send("expected_#{method}")
  end

  def expected_total
    expected_cash + expected_debit + expected_credit + expected_pix
  end

  def closed_by_other?
    closed_by_id != user_id
  end

  # Positiva: sobra no caixa. Negativa: falta.
  def cash_difference
    counted_cash - expected_cash
  end

  private
    def snapshot_receipts
      self.closed_by ||= user
      self.closed_at ||= Time.current
      self.opened_at = self.class.last_for(user)&.closed_at if user && opened_at.nil?
      return unless user

      receipts.totals.each { |method, total| self["expected_#{method}"] = total }
      self.receipts_count = receipts.count
    end

    def closes_after_previous
      errors.add(:closed_at, :before_previous) if opened_at && closed_at && closed_at <= opened_at
    end
end
