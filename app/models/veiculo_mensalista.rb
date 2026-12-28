# Veículo de um mensalista. A placa é guardada sem hífen e em maiúsculas.
class VeiculoMensalista < ApplicationRecord
  self.table_name = "veiculos_mensalistas"

  alias_attribute :monthly_customer_id, :mensalista_id
  alias_attribute :plate, :placa
  alias_attribute :description, :descricao

  # Padrão antigo (ABC1234) e Mercosul (ABC1D23)
  PLATE_FORMAT = /\A[A-Z]{3}\d[A-Z0-9]\d{2}\z/

  belongs_to :monthly_customer, class_name: "Mensalista", foreign_key: :mensalista_id, inverse_of: :vehicles

  normalizes :plate, with: ->(plate) { plate.upcase.gsub(/[^A-Z0-9]/, "") }
  normalizes :description, with: ->(description) { description.squish.presence }

  validates :plate, presence: true, uniqueness: true
  validates :plate, format: { with: PLATE_FORMAT }, allow_blank: true
  validates :description, length: { maximum: 60 }
end
