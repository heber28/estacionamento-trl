# Tudo o que um operador recebeu num período: saídas de tickets, mensalidades
# e outros recebimentos. O período vai de `from` (exclusivo; nulo = desde o
# início) até `to` (inclusivo), para que fechamentos seguidos não se sobreponham.
class RecebimentosDoTurno
  SOURCES = %i[ parking monthly other ].freeze

  attr_reader :user, :from, :to

  def initialize(user, from:, to:)
    @user = user
    @from = from
    @to = to
  end

  def tickets
    within(Ticket.where(exit_user: user), :exited_at)
  end

  def ticket_payments
    Pagamento.where(ticket: tickets.select(:id))
  end

  def monthly_payments
    within(PagamentoMensalista.where(user: user), :paid_at)
  end

  def other_receipts
    within(OutroRecebimento.where(user: user), :received_at)
  end

  # Correções de admin em recebimentos deste período
  def corrections
    within(CorrecaoDeTurno.where(operator: user), :received_at)
  end

  # { parking: { "cash" => 10.0, ... }, monthly: {...}, other: {...} }
  def totals_by_source
    @totals_by_source ||= {
      parking: ticket_payments.group(:payment_method).sum(:amount),
      monthly: monthly_payments.group(:payment_method).sum(:amount),
      other: other_receipts.group(:payment_method).sum(:amount)
    }
  end

  # { "cash" => 10.0, "debit" => 0, "credit" => 0, "pix" => 5.0 }
  def totals
    Pagamento.payment_methods.keys.index_with do |method|
      totals_by_source.values.sum { |by_method| by_method.fetch(method, 0) }
    end
  end

  def count
    tickets.count + monthly_payments.count + other_receipts.count
  end

  def last_received_at
    [ tickets.maximum(:exited_at), monthly_payments.maximum(:paid_at), other_receipts.maximum(:received_at) ].compact.max
  end

  private
    def within(scope, column)
      scope = scope.where(scope.arel_table[column].gt(from)) if from
      scope.where(column => ..to)
    end
end
