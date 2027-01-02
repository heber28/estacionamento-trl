# Taxa e prazo para o dinheiro cair na conta, no cartão e no Pix. Vale para as
# próximas saídas: nos pagamentos já feitos fica gravado o que foi calculado.
class TaxaDeCartao < ApplicationRecord
  self.table_name = "taxas_de_cartao"

  METHODS = %w[ debit credit pix ].freeze

  alias_attribute :payment_method, :forma_pagamento
  alias_attribute :percentage, :percentual
  alias_attribute :days_to_credit, :dias_para_credito

  enum :payment_method, Pagamento.payment_methods.slice(*METHODS), validate: true

  validates :payment_method, uniqueness: true
  validates :percentage, numericality: { greater_than_or_equal_to: 0, less_than: 100 }
  validates :days_to_credit, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 365 }

  def human_payment_method
    Pagamento.human_payment_method(payment_method)
  end

  def fee_for(amount)
    (amount * percentage / 100).round(2)
  end

  # Caminho inverso: o valor bruto aproximado de um valor já sem a taxa
  def gross_for(net_amount)
    (net_amount / (1 - percentage / 100)).round(2)
  end

  # Dias corridos depois da venda; se não cair em dia útil, o primeiro seguinte
  def credit_date_for(date)
    DiaUtil.on_or_after(date + days_to_credit)
  end
end
