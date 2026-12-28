class TabelaDePreco < ApplicationRecord
  self.table_name = "tabelas_de_preco"

  alias_attribute :name, :nome
  alias_attribute :tolerance_minutes, :minutos_tolerancia
  alias_attribute :first_period_minutes, :minutos_primeiro_periodo
  alias_attribute :first_period_price, :valor_primeiro_periodo
  alias_attribute :additional_period_minutes, :minutos_periodo_adicional
  alias_attribute :additional_period_price, :valor_periodo_adicional
  alias_attribute :daily_price, :valor_diaria
  alias_attribute :active, :ativo

  MINUTES_PER_DAY = 24 * 60

  has_many :tickets, foreign_key: :tabela_de_preco_id, dependent: :restrict_with_error

  validates :name, presence: true, length: { maximum: 100 }
  validates :tolerance_minutes, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :first_period_minutes, :additional_period_minutes,
    numericality: { only_integer: true, greater_than: 0 }
  validates :first_period_price, :additional_period_price,
    numericality: { greater_than_or_equal_to: 0 }
  validates :daily_price, numericality: { greater_than: 0 }, allow_nil: true

  # Só uma tabela fica ativa: ativar esta desativa a anterior.
  before_save :deactivate_others, if: -> { active? && (new_record? || will_save_change_to_active?) }

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(active: :desc, created_at: :desc) }

  # Tabela usada para os novos tickets
  def self.current
    active.first
  end

  # Valor a cobrar por uma permanência de `duration_minutes` minutos.
  #
  # - Dentro da tolerância: grátis.
  # - Primeiro período cobrado integralmente; cada período adicional
  #   (ou fração dele) cobrado em seguida.
  # - Se houver diária, cada 24h completas custam uma diária e o restante
  #   nunca passa do valor de uma diária.
  def price_for(duration_minutes)
    minutes = duration_minutes.to_f.ceil
    return BigDecimal("0") if minutes <= tolerance_minutes

    if daily_price.present?
      days, remainder = minutes.divmod(MINUTES_PER_DAY)
      days * daily_price + [ period_price(remainder), daily_price ].min
    else
      period_price(minutes)
    end
  end

  private
    def deactivate_others
      self.class.active.where.not(id: id).update_all(active: false, updated_at: Time.current)
    end

    def period_price(minutes)
      return BigDecimal("0") if minutes <= 0

      extra_minutes = [ minutes - first_period_minutes, 0 ].max
      extra_periods = (extra_minutes.to_f / additional_period_minutes).ceil
      first_period_price + extra_periods * additional_period_price
    end
end
