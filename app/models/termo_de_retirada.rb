# Termo de retirada sem comprovante: dados do veículo, do responsável e do
# condutor quando o veículo sai sem apresentar o ticket.
class TermoDeRetirada < ApplicationRecord
  self.table_name = "termos_de_retirada"

  alias_attribute :monthly_customer_id, :mensalista_id
  alias_attribute :user_id, :usuario_id
  alias_attribute :plate, :placa
  alias_attribute :year, :ano
  alias_attribute :renavam_code, :codigo_renavam
  alias_attribute :name, :nome
  alias_attribute :address, :endereco
  alias_attribute :city, :cidade
  alias_attribute :state, :uf
  alias_attribute :phone, :telefone
  alias_attribute :driver, :condutor
  alias_attribute :document, :documento
  alias_attribute :days_count, :diarias

  STATES = %w[ AC AL AP AM BA CE DF ES GO MA MT MS MG PA PB PR PE PI RJ RN RS RO RR SC SP SE TO ].freeze

  belongs_to :monthly_customer, class_name: "Mensalista", foreign_key: :mensalista_id, optional: true
  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # quem cadastrou

  normalizes :plate, with: ->(plate) { VeiculoMensalista.normalize_value_for(:plate, plate) }
  normalizes :renavam_code, with: ->(code) { code.gsub(/[\s.-]/, "") }
  normalizes :cpf, with: ->(cpf) { Cpf.normalize(cpf) }
  normalizes :name, :address, :city, :phone, :driver, :document, with: ->(text) { text.squish }

  validates :plate, :renavam_code, :name, :address, :city, :cpf, :phone, :driver, :document, presence: true
  validates :plate, format: { with: VeiculoMensalista::PLATE_FORMAT }, allow_blank: true
  validates :renavam_code, format: { with: /\A\d{9,11}\z/ }, allow_blank: true
  validates :year, numericality: { only_integer: true, greater_than_or_equal_to: 1900,
                                   less_than_or_equal_to: ->(_) { Date.current.year + 1 } }
  validates :state, inclusion: { in: STATES }
  validates :days_count, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 10_000 }
  validates :name, :city, :driver, length: { maximum: 100 }
  validates :address, length: { maximum: 200 }
  validates :phone, length: { maximum: 30 }
  validates :document, length: { maximum: 50 }
  validates :monthly_customer, presence: true, if: :monthly_customer_id?
  validate :cpf_must_be_valid

  scope :recent_first, -> { order(created_at: :desc, id: :desc) }

  # Busca por parte do nome ou da placa
  def matches?(query)
    plate_query = query.upcase.gsub(/[^A-Z0-9]/, "")
    BuscaPorTexto.matches?(name, query) || (plate_query.present? && plate.include?(plate_query))
  end

  private
    def cpf_must_be_valid
      errors.add(:cpf, :invalid) if cpf.present? && !Cpf.valid?(cpf)
    end
end
