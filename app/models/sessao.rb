class Sessao < ApplicationRecord
  self.table_name = "sessoes"

  alias_attribute :user_id, :usuario_id
  alias_attribute :ip_address, :endereco_ip
  alias_attribute :user_agent, :navegador

  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id
end
