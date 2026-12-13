# Produto vendido no balcão (ex.: água, café, lavagem).
class Product < ApplicationRecord
  has_many :sale_items, dependent: :restrict_with_error

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, length: { maximum: 100 }, uniqueness: { case_sensitive: false }
  validates :price, numericality: { greater_than: 0 }

  scope :active, -> { where(active: true) }

  # Ativos primeiro, em ordem alfabética ignorando acentos e maiúsculas
  # (o SQLite ordenaria "Água" depois de "Café").
  def self.ordered
    all.sort_by { |product| [ product.active? ? 0 : 1, product.sort_key ] }
  end

  def sort_key
    ActiveSupport::Inflector.transliterate(name).downcase
  end
end
