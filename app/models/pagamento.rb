# Parte do valor recebido na saída de um ticket, numa forma de pagamento.
class Pagamento < ApplicationRecord
  self.table_name = "pagamentos"

  alias_attribute :payment_method, :forma_pagamento
  alias_attribute :amount, :valor
  alias_attribute :tendered, :valor_entregue
  alias_attribute :credited_on, :data_credito
  alias_attribute :card_fee, :valor_taxa_cartao
  alias_attribute :net_amount, :valor_liquido

  belongs_to :ticket

  enum :payment_method, { cash: 0, debit: 1, credit: 2, pix: 3 }, validate: true

  validates :amount, numericality: { greater_than: 0 }
  validates :payment_method, uniqueness: { scope: :ticket_id }, if: :ticket_id?
  validates :tendered, absence: true, unless: :cash?
  validate :tendered_covers_amount, if: -> { cash? && tendered && amount }

  before_create :calculate_card_settlement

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

  def card?
    debit? || credit?
  end

  private
    # Taxa, valor líquido e data do crédito, com a taxa cadastrada agora. Ficam
    # nulos se não for cartão ou se a forma não tiver taxa cadastrada.
    def calculate_card_settlement
      return unless card? && (rate = TaxaDeCartao.find_by(payment_method: payment_method))

      self.card_fee = rate.fee_for(amount)
      self.net_amount = amount - card_fee
      self.credited_on = rate.credit_date_for(ticket.exited_at.to_date)
    end

    def tendered_covers_amount
      errors.add(:tendered, :less_than_amount) if tendered < amount
    end
end
