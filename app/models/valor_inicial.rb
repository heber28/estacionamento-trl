# Dinheiro recebido no sistema anterior que ainda não tinha ido para o banco.
# Entra em "a depositar" junto com os turnos fechados e, como eles, vai inteiro
# num único depósito.
class ValorInicial < ApplicationRecord
  self.table_name = "valores_iniciais"

  alias_attribute :user_id, :usuario_id
  alias_attribute :amount, :valor
  alias_attribute :dated_on, :data
  alias_attribute :description, :descricao

  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # quem cadastrou
  belongs_to :bank_deposit, class_name: "DepositoBancario", foreign_key: :deposito_bancario_id,
             inverse_of: :initial_amounts, optional: true # nulo: ainda a depositar

  normalizes :description, with: ->(description) { description.squish.presence }

  validates :amount, numericality: { greater_than: 0, less_than: 100_000_000 }
  validates :dated_on, presence: true
  validates :description, length: { maximum: 200 }
  validate :not_in_future

  scope :to_deposit, -> { where(deposito_bancario_id: nil) }

  def cash_to_deposit
    amount
  end

  private
    def not_in_future
      errors.add(:dated_on, :in_future) if dated_on && dated_on > Date.current
    end
end
