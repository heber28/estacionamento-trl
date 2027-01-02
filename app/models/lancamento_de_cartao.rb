# Total do dia de uma bandeira que caiu na conta, importado do extrato bancário
# (ver ExtratoDeCartao). O extrato só traz o valor líquido: o bruto e a taxa são
# calculados com a taxa cadastrada na hora da importação e ficam gravados.
class LancamentoDeCartao < ApplicationRecord
  self.table_name = "lancamentos_de_cartao"

  METHODS = %w[ debit credit ].freeze
  BRANDS = { "MC" => "Mastercard", "VS" => "Visa", "EL" => "Elo" }.freeze

  alias_attribute :user_id, :usuario_id
  alias_attribute :payment_method, :forma_pagamento
  alias_attribute :brand, :bandeira
  alias_attribute :credited_on, :data_credito
  alias_attribute :gross_amount, :valor_bruto
  alias_attribute :admin_fee, :taxa_admin
  alias_attribute :net_amount, :valor_liquido

  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # quem importou

  enum :payment_method, Pagamento.payment_methods.slice(*METHODS), validate: true

  validates :brand, :credited_on, presence: true
  validates :gross_amount, :net_amount, numericality: { greater_than: 0, less_than: 100_000_000 }
  validates :admin_fee, numericality: { greater_than_or_equal_to: 0 }

  scope :credited_in_month, ->(date) { where(credited_on: date.all_month) }
  scope :recent_first, -> { order(credited_on: :desc, id: :desc) }

  # Preenche o bruto e a taxa a partir do líquido
  def calculate_from(rate)
    self.gross_amount = rate.gross_for(net_amount)
    self.admin_fee = gross_amount - net_amount
  end

  # O que identifica o lançamento no extrato
  def statement_key
    [ credited_on, payment_method, brand, net_amount ]
  end

  def human_payment_method
    Pagamento.human_payment_method(payment_method)
  end

  # Bandeira desconhecida aparece com o código do extrato
  def human_brand
    BRANDS.fetch(brand, brand)
  end
end
