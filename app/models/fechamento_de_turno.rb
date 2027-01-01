# Fechamento de turno: o operador informa o dinheiro contado e o sistema
# guarda o que ele recebeu desde o fechamento anterior, por forma de pagamento.
class FechamentoDeTurno < ApplicationRecord
  self.table_name = "fechamentos_de_turno"

  # Sem nenhum recebimento por esse tempo, o turno é considerado esquecido
  FORGOTTEN_AFTER = 4.hours

  alias_attribute :user_id, :usuario_id
  alias_attribute :opened_at, :aberto_em
  alias_attribute :closed_at, :fechado_em
  alias_attribute :expected_cash, :dinheiro_esperado
  alias_attribute :expected_debit, :debito_esperado
  alias_attribute :expected_credit, :credito_esperado
  alias_attribute :expected_pix, :pix_esperado
  alias_attribute :counted_cash, :dinheiro_contado
  alias_attribute :receipts_count, :quantidade_recebimentos
  alias_attribute :notes, :observacoes
  alias_attribute :closed_by_id, :fechado_por_id
  alias_attribute :automatic, :automatico

  belongs_to :user, class_name: "Usuario", foreign_key: :usuario_id # operador dono do turno
  belongs_to :closed_by, foreign_key: :fechado_por_id, class_name: "Usuario" # quem fechou: o operador ou um admin
  belongs_to :bank_deposit, class_name: "DepositoBancario", foreign_key: :deposito_bancario_id,
             inverse_of: :shift_closings, optional: true # nulo: dinheiro ainda a depositar

  validates :closed_at, presence: true
  validates :counted_cash, numericality: { greater_than_or_equal_to: 0 }, unless: :uncounted?
  validates :notes, length: { maximum: 500 }
  validate :closes_after_previous, on: :create

  before_validation :snapshot_receipts, on: :create

  scope :closed_on, ->(date) { where(closed_at: date.in_time_zone.all_day) }
  # Turnos com dinheiro que ainda não foi para o banco (mesma regra de cash_to_deposit)
  scope :to_deposit, -> {
    where(deposito_bancario_id: nil).where("COALESCE(dinheiro_contado, dinheiro_esperado) > 0")
  }

  # Último fechamento do operador
  def self.last_for(user)
    where(user: user).order(closed_at: :desc).first
  end

  # O recebimento feito pelo operador nesse horário já entrou num fechamento?
  def self.covers?(user, time)
    where(user: user).where(closed_at: time..).exists?
  end

  # Fechamento que contém o recebimento feito pelo operador nesse horário
  def self.covering(user, time)
    where(user: user).where(closed_at: time..).order(:closed_at).first
  end

  # { user_id => horário do último fechamento }, para checar vários recebimentos
  def self.last_closed_at_by_user
    group(:user_id).maximum(:closed_at)
  end

  # Turno em aberto do operador: começa no fim do fechamento anterior
  def self.open_for(user, at: Time.current)
    new(user: user, opened_at: last_for(user)&.closed_at, closed_at: at)
  end

  # Fecha os turnos que os operadores esqueceram abertos
  def self.close_forgotten
    Usuario.find_each { |user| close_forgotten_for(user) }
  end

  # O turno termina no último recebimento: fica no dia em que foi trabalhado e
  # não alcança uma saída que esteja sendo registrada agora. Como no fechamento
  # manual, o operador sai do sistema, menos nos logins feitos depois disso.
  def self.close_forgotten_for(user)
    last_receipt_at = open_for(user).receipts.last_received_at
    return if last_receipt_at.nil? || last_receipt_at > FORGOTTEN_AFTER.ago

    transaction do
      open_for(user, at: last_receipt_at).update!(automatic: true)
      user.sessions.where(created_at: ..last_receipt_at).destroy_all
    end
  rescue ActiveRecord::RecordNotUnique
    # outra requisição fechou o mesmo turno ao mesmo tempo
  end
  private_class_method :close_forgotten_for

  def receipts
    RecebimentosDoTurno.new(user, from: opened_at, to: closed_at)
  end

  # O horário cai dentro deste turno?
  def covers_time?(time)
    (opened_at.nil? || time > opened_at) && time <= closed_at
  end

  # Refaz os valores esperados depois de uma correção nos tickets do turno.
  # O dinheiro contado continua o que foi informado no fechamento.
  def recalculate!
    assign_totals
    save!
  end

  def expected(method)
    public_send("expected_#{method}")
  end

  def expected_total
    expected_cash + expected_debit + expected_credit + expected_pix
  end

  def closed_by_other?
    closed_by_id != user_id
  end

  # Fechado pelo sistema, sem ninguém contar o dinheiro
  def uncounted?
    automatic? && counted_cash.nil?
  end

  # Positiva: sobra no caixa. Negativa: falta. Nula: dinheiro não contado.
  def cash_difference
    counted_cash - expected_cash unless uncounted?
  end

  # O dinheiro contado ou, se ninguém contou, o esperado
  def cash_to_deposit
    counted_cash || expected_cash
  end

  private
    def snapshot_receipts
      self.closed_by ||= user
      self.closed_at ||= Time.current
      self.opened_at = self.class.last_for(user)&.closed_at if user && opened_at.nil?
      return unless user

      assign_totals
    end

    def assign_totals
      receipts.totals.each { |method, total| self["expected_#{method}"] = total }
      self.receipts_count = receipts.count
    end

    def closes_after_previous
      errors.add(:closed_at, :before_previous) if opened_at && closed_at && closed_at <= opened_at
    end
end
