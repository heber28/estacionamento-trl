# Correção feita por um admin nos recebimentos de um turno, aberto ou fechado:
# tickets (incluir, alterar o pagamento, apagar) e outros recebimentos (alterar,
# excluir). Guarda quem corrigiu, o motivo e os dados antes e depois; continua
# existindo mesmo quando o ticket ou o recebimento é apagado.
class CorrecaoDeTurno < ApplicationRecord
  self.table_name = "correcoes_de_turno"

  alias_attribute :admin_id, :administrador_id
  alias_attribute :operator_id, :operador_id
  alias_attribute :kind, :tipo
  alias_attribute :reason, :motivo
  alias_attribute :received_at, :recebido_em
  alias_attribute :before_data, :dados_antes
  alias_attribute :after_data, :dados_depois
  alias_attribute :other_receipt_id, :outro_recebimento_id

  belongs_to :admin, foreign_key: :administrador_id, class_name: "Usuario"
  belongs_to :operator, foreign_key: :operador_id, class_name: "Usuario" # dono do turno

  enum :kind, { ticket_included: 0, payment_changed: 1, ticket_removed: 2,
                receipt_changed: 3, receipt_removed: 4 }, validate: true

  normalizes :reason, with: ->(reason) { reason.squish }

  validates :reason, presence: true, length: { maximum: 255 }
  validates :received_at, presence: true
  validate :one_record

  class << self
    # Põe no turno do operador um ticket com saída em `at`. `checkout` são os
    # argumentos de Ticket#check_out (payments, cash_tendered, discount_reason).
    def include_ticket(ticket, operator:, at:, admin:, reason:, **checkout)
      apply(:ticket_included, ticket, operator: operator, admin: admin, reason: reason) do
        ticket.check_out(at: at, user: operator, **checkout)
      end
    end

    def change_payment(ticket, admin:, reason:, **payment)
      apply(:payment_changed, ticket, operator: ticket.exit_user, admin: admin, reason: reason) do
        ticket.correct_payments(**payment)
      end
    end

    def remove_ticket(ticket, admin:, reason:)
      apply(:ticket_removed, ticket, operator: ticket.exit_user, admin: admin, reason: reason) { ticket.destroy }
    end

    # `attributes`: tipo, número do documento, descrição, valor e forma
    def change_receipt(receipt, attributes, admin:, reason:)
      apply(:receipt_changed, receipt, operator: receipt.user, admin: admin, reason: reason) do
        receipt.update(attributes)
      end
    end

    def remove_receipt(receipt, admin:, reason:)
      apply(:receipt_removed, receipt, operator: receipt.user, admin: admin, reason: reason) { receipt.destroy }
    end

    private
      # Executa a alteração, registra a correção e recalcula o fechamento que
      # contém o recebimento: ou tudo é gravado, ou nada. Os erros ficam no registro.
      def apply(kind, record, operator:, admin:, reason:)
        correction = new(kind: kind, operator: operator, admin: admin, reason: reason.to_s)
        correction.validate
        if correction.errors.include?(:reason)
          record.errors.add(:base, I18n.t("correcoes_de_turno.invalid_reason"))
          return false
        end

        applied = false
        transaction do
          correction.before_data = snapshot(record) unless correction.ticket_included?
          raise ActiveRecord::Rollback unless yield

          correction.after_data = snapshot(record) unless correction.ticket_removed? || correction.receipt_removed?
          correction.record = record
          correction.save!
          FechamentoDeTurno.covering(operator, correction.received_at)&.recalculate!
          applied = true
        end
        applied
      end

      def snapshot(record)
        record.is_a?(Ticket) ? ticket_snapshot(record) : receipt_snapshot(record)
      end

      def ticket_snapshot(ticket)
        {
          "entered_at" => ticket.entered_at.iso8601,
          "exited_at" => ticket.exited_at.iso8601,
          "amount_due" => ticket.amount_due.to_s,
          "amount" => ticket.amount.to_s,
          "discount_reason" => ticket.discount_reason,
          "monthly_customer" => ticket.monthly_customer&.name,
          "agreement" => ticket.agreement&.company_name,
          "payments" => ticket.payments.map do |payment|
            { "method" => payment.payment_method, "amount" => payment.amount.to_s, "tendered" => payment.tendered&.to_s }
          end
        }
      end

      def receipt_snapshot(receipt)
        {
          "receipt_type" => receipt.receipt_type,
          "document_number" => receipt.document_number,
          "description" => receipt.description,
          "payment_method" => receipt.payment_method,
          "amount" => receipt.amount.to_s
        }
      end
  end

  def record=(record)
    if record.is_a?(Ticket)
      self.ticket_id = record.id
      self.received_at = record.exited_at
    else
      self.other_receipt_id = record.id
      self.received_at = record.received_at
    end
  end

  def ticket?
    ticket_id.present?
  end

  # "Ticket 000142-8" ou "Outro recebimento"
  def subject
    ticket? ? "Ticket #{Ticket.format_number(ticket_id)}" : OutroRecebimento.model_name.human
  end

  def human_kind
    I18n.t("activerecord.attributes.correcao_de_turno.kinds.#{kind}")
  end

  private
    def one_record
      errors.add(:base, :one_record) unless ticket_id.present? ^ other_receipt_id.present?
    end
end
