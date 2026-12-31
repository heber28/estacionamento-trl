# Recebimento avulso no caixa, fora de tickets e mensalidades (ex.: chave
# perdida, aluguel de espaço).
class OutroRecebimento < ApplicationRecord
  self.table_name = "outros_recebimentos"

  alias_attribute :user_id, :usuario_id
  alias_attribute :description, :descricao
  alias_attribute :amount, :valor
  alias_attribute :received_at, :recebido_em
  alias_attribute :payment_method, :forma_pagamento
  alias_attribute :receipt_type, :tipo
  alias_attribute :document_number, :numero_documento

  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # quem recebeu

  enum :payment_method, Pagamento.payment_methods, validate: true
  enum :receipt_type, {
    bath_fee: 0, debt_statement: 1, collection_document: 2,
    compensation_receipt: 3, bus_fee: 4, terminal_usage_fee: 5
  }, validate: true

  normalizes :description, with: ->(description) { description.squish }
  normalizes :document_number, with: ->(number) { number.squish.presence }

  validates :description, length: { maximum: 200 }
  validates :document_number, length: { maximum: 50 }
  validates :amount, numericality: { greater_than: 0 }
  validates :received_at, presence: true

  before_validation do
    self.received_at ||= Time.current
    self.description ||= "" # opcional, mas a coluna não aceita nulo
  end

  scope :received_on, ->(date) { where(received_at: date.in_time_zone.all_day) }

  def self.receipt_type_options
    receipt_types.keys.map { |key| [ human_receipt_type(key), key ] }
  end

  def self.human_receipt_type(key)
    I18n.t("activerecord.attributes.outro_recebimento.receipt_types.#{key}")
  end

  # Nulo nos recebimentos lançados antes de existir o tipo
  def human_receipt_type
    self.class.human_receipt_type(receipt_type) if receipt_type
  end

  # Como o recebimento é citado nas mensagens: a descrição ou, sem ela, o tipo
  def label
    description.presence || human_receipt_type
  end

  def human_payment_method
    Pagamento.human_payment_method(payment_method)
  end
end
