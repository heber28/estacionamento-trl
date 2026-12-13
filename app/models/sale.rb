# Venda avulsa de produtos no balcão.
class Sale < ApplicationRecord
  belongs_to :user # quem vendeu
  has_many :items, class_name: "SaleItem", dependent: :destroy, inverse_of: :sale

  enum :payment_method, Payment.payment_methods, validate: true

  before_validation :set_defaults

  validates :sold_at, presence: true
  validates :total, numericality: { greater_than: 0 }, if: -> { items.any? }
  validate :must_have_items
  validates :tendered, absence: true, unless: :cash?
  validate :tendered_covers_total, if: -> { cash? && tendered && total }

  scope :sold_on, ->(date) { where(sold_at: date.in_time_zone.all_day) }

  # Monta a venda a partir das quantidades digitadas: { product_id => quantidade }.
  # Produtos inativos ou desconhecidos e quantidades em branco ou zero ficam
  # de fora; quantidade inválida vira erro na venda.
  def self.build_from(quantities, **attributes)
    sale = new(attributes)
    products = Product.active.where(id: quantities.keys).index_by { |product| product.id.to_s }
    quantities.each do |product_id, text|
      product = products[product_id.to_s]
      next unless product && text.to_s.strip.present?

      quantity = Integer(text.to_s.strip, 10, exception: false)
      if quantity.nil? || quantity.negative?
        sale.invalid_quantities << product.name
      elsif quantity.positive?
        sale.items.build(product: product, quantity: quantity, unit_price: product.price)
      end
    end
    sale
  end

  def invalid_quantities
    @invalid_quantities ||= []
  end

  def human_payment_method
    Payment.human_payment_method(payment_method)
  end

  # Troco devolvido (só em dinheiro, quando informado o valor entregue)
  def change_due
    tendered - total if tendered && total
  end

  private
    def set_defaults
      self.sold_at ||= Time.current
      self.total = items.reject(&:marked_for_destruction?).sum(&:subtotal) if new_record?
    end

    def must_have_items
      invalid_quantities.each { |name| errors.add(:base, :invalid_quantity, product: name) }
      errors.add(:base, :no_items) if items.empty? && invalid_quantities.empty?
    end

    def tendered_covers_total
      errors.add(:tendered, :less_than_total) if tendered < total
    end
end
