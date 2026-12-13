# Convênio: empresa parceira cujos clientes têm parte da permanência abonada.
class Agreement < ApplicationRecord
  has_many :tickets, dependent: :restrict_with_error

  normalizes :company_name, with: ->(name) { name.squish }

  validates :company_name, presence: true, length: { maximum: 100 },
    uniqueness: { case_sensitive: false }
  validates :free_minutes, numericality: { only_integer: true, greater_than: 0 }

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(active: :desc, company_name: :asc) }
end
