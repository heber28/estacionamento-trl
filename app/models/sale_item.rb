# Item de uma venda. O preço unitário é o do produto no momento da venda.
class SaleItem < ApplicationRecord
  belongs_to :sale
  belongs_to :product

  validates :quantity, numericality: { only_integer: true, greater_than: 0 }
  validates :unit_price, numericality: { greater_than: 0 }

  def subtotal
    quantity * unit_price
  end
end
