class Usuario < ApplicationRecord
  self.table_name = "usuarios"

  alias_attribute :name, :nome
  alias_attribute :username, :login
  alias_attribute :role, :perfil
  alias_attribute :active, :ativo

  USERNAME_FORMAT = /\A[a-z0-9._-]{3,30}\z/

  has_secure_password
  has_many :sessions, class_name: "Sessao", foreign_key: :usuario_id, dependent: :destroy
  has_many :entry_tickets, class_name: "Ticket", foreign_key: :usuario_entrada_id, inverse_of: :entry_user
  has_many :exit_tickets, class_name: "Ticket", foreign_key: :usuario_saida_id, inverse_of: :exit_user
  has_many :other_receipts, class_name: "OutroRecebimento", foreign_key: :usuario_id, dependent: :restrict_with_error
  has_many :shift_closings, class_name: "FechamentoDeTurno", foreign_key: :usuario_id, dependent: :restrict_with_error

  enum :role, { operator: 0, admin: 1 }, validate: true

  normalizes :username, with: ->(username) { username.strip.downcase }

  validates :name, presence: true, length: { maximum: 100 }
  validates :username, presence: true, uniqueness: true
  validates :username, format: { with: USERNAME_FORMAT }, allow_blank: true
  validates :password, length: { minimum: 8 }, allow_nil: true

  # Usuário desativado perde as sessões abertas
  after_update :terminate_sessions, if: -> { saved_change_to_active?(to: false) }

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(active: :desc, name: :asc) }

  def self.role_options
    roles.keys.map { |key| [ human_role(key), key ] }
  end

  def self.human_role(key)
    I18n.t("activerecord.attributes.usuario.roles.#{key}")
  end

  # Login: só usuários ativos
  def self.authenticate_active(username:, password:)
    user = authenticate_by(username: username, password: password)
    user if user&.active?
  end

  def human_role
    self.class.human_role(role) if role
  end

  private
    def terminate_sessions
      sessions.destroy_all
    end
end
