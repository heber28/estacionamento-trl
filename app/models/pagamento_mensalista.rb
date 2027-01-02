# Mensalidade paga por um mensalista, referente a um mês.
class PagamentoMensalista < ApplicationRecord
  self.table_name = "pagamentos_mensalistas"

  alias_attribute :monthly_customer_id, :mensalista_id
  alias_attribute :user_id, :usuario_id
  alias_attribute :reference_month, :mes_referencia
  alias_attribute :amount, :valor
  alias_attribute :payment_method, :forma_pagamento
  alias_attribute :paid_at, :pago_em

  belongs_to :monthly_customer, class_name: "Mensalista", foreign_key: :mensalista_id
  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # quem recebeu

  enum :payment_method, Pagamento.payment_methods, validate: true

  validates :reference_month, presence: true, uniqueness: { scope: :monthly_customer_id }
  validate :reference_month_is_first_day
  validates :amount, numericality: { greater_than: 0 }
  validates :paid_at, presence: true
  validate :customer_must_not_be_exempt, on: :create

  scope :paid_on, ->(date) { where(paid_at: date.in_time_zone.all_day) }

  def human_payment_method
    Pagamento.human_payment_method(payment_method)
  end

  # Só a última mensalidade pode ser estornada, para não abrir buracos.
  def latest?
    reference_month == monthly_customer.payments.maximum(:reference_month)
  end

  private
    def customer_must_not_be_exempt
      errors.add(:base, :exempt_customer) if monthly_customer&.exempt?
    end

    def reference_month_is_first_day
      errors.add(:reference_month, :invalid) if reference_month && reference_month.day != 1
    end
end
