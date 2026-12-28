# Parte do valor recebido na saída de um ticket, numa forma de pagamento.
class Pagamento < ApplicationRecord
  self.table_name = "pagamentos"

  alias_attribute :payment_method, :forma_pagamento
  alias_attribute :amount, :valor
  alias_attribute :tendered, :valor_entregue

  belongs_to :ticket

  enum :payment_method, { cash: 0, debit: 1, credit: 2, pix: 3 }, validate: true

  validates :amount, numericality: { greater_than: 0 }
  validates :payment_method, uniqueness: { scope: :ticket_id }, if: :ticket_id?
  validates :tendered, absence: true, unless: :cash?
  validate :tendered_covers_amount, if: -> { cash? && tendered && amount }

  def self.method_options
    payment_methods.keys.map { |key| [ human_payment_method(key), key ] }
  end

  def self.human_payment_method(key)
    I18n.t("activerecord.attributes.pagamento.payment_methods.#{key}")
  end

  # Troco devolvido ao cliente (só em dinheiro, quando informado o entregue)
  def change_due
    tendered - amount if tendered && amount
  end

  def human_payment_method
    self.class.human_payment_method(payment_method)
  end

  private
    def tendered_covers_amount
      errors.add(:tendered, :less_than_amount) if tendered < amount
    end
end
