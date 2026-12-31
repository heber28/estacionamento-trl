# Convênio: empresa parceira cujos clientes têm parte da permanência abonada,
# ou toda ela, quando o convênio é sem limite.
class Convenio < ApplicationRecord
  self.table_name = "convenios"

  alias_attribute :company_name, :empresa
  alias_attribute :free_minutes, :minutos_abonados
  alias_attribute :unlimited, :sem_limite
  alias_attribute :active, :ativo

  has_many :tickets, foreign_key: :convenio_id, dependent: :restrict_with_error

  normalizes :company_name, with: ->(name) { name.squish }

  before_validation -> { self.free_minutes = nil }, if: :unlimited?

  validates :company_name, presence: true, length: { maximum: 100 },
    uniqueness: { case_sensitive: false }
  validates :free_minutes, numericality: { only_integer: true, greater_than: 0 }, unless: :unlimited?

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(active: :desc, company_name: :asc) }

  def company_name_matches?(query)
    BuscaPorTexto.matches?(company_name, query)
  end
end
