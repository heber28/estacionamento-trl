module SalesHelper
  # "2× Água mineral, 1× Café", em ordem alfabética (ignorando acentos)
  def sale_items_description(sale)
    sale.items
      .sort_by { |item| item.product.sort_key }
      .map { |item| "#{item.quantity}× #{item.product.name}" }
      .join(", ")
  end
end
