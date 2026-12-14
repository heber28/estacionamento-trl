# Recebimento avulso no caixa, fora de tickets e mensalidades (ex.: chave
# perdida, aluguel de espaço).
class OtherReceipt < ApplicationRecord
  belongs_to :user # quem recebeu

  enum :payment_method, Payment.payment_methods, validate: true

  normalizes :description, with: ->(description) { description.squish }

  validates :description, presence: true, length: { maximum: 200 }
  validates :amount, numericality: { greater_than: 0 }
  validates :received_at, presence: true

  before_validation { self.received_at ||= Time.current }

  scope :received_on, ->(date) { where(received_at: date.in_time_zone.all_day) }

  def human_payment_method
    Payment.human_payment_method(payment_method)
  end
end
