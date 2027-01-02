# Crédito de vendas no cartão que caiu na conta, digitado a partir do extrato
# bancário. Não altera os pagamentos dos tickets.
class LancamentoDeCartao < ApplicationRecord
  self.table_name = "lancamentos_de_cartao"

  METHODS = %w[ debit credit ].freeze

  alias_attribute :user_id, :usuario_id
  alias_attribute :payment_method, :forma_pagamento
  alias_attribute :credited_on, :data_credito
  alias_attribute :gross_amount, :valor_bruto
  alias_attribute :admin_fee, :taxa_admin
  alias_attribute :net_amount, :valor_liquido

  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # quem cadastrou

  enum :payment_method, Pagamento.payment_methods.slice(*METHODS), validate: true

  validates :credited_on, presence: true
  validates :gross_amount, :net_amount, numericality: { greater_than: 0, less_than: 100_000_000 }
  validates :admin_fee, numericality: { greater_than_or_equal_to: 0, less_than: 100_000_000 }
  validate :not_in_future
  validate :amounts_add_up

  scope :credited_in_month, ->(date) { where(credited_on: date.all_month) }
  scope :recent_first, -> { order(credited_on: :desc, id: :desc) }

  def self.method_options
    METHODS.map { |key| [ Pagamento.human_payment_method(key), key ] }
  end

  def human_payment_method
    Pagamento.human_payment_method(payment_method)
  end

  private
    def not_in_future
      errors.add(:credited_on, :in_future) if credited_on && credited_on > Date.current
    end

    # Pega erro de digitação: os três valores vêm do extrato
    def amounts_add_up
      return if errors.any? || gross_amount - admin_fee == net_amount

      errors.add(:base, :amounts_mismatch)
    end
end
