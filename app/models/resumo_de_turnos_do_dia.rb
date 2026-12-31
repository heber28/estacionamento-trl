# Resumo dos turnos fechados num dia: o que cada operador recebeu em cada forma,
# o dinheiro contado e a diferença, com os totais do dia. No dia de hoje,
# também os turnos ainda em aberto que já têm recebimentos.
class ResumoDeTurnosDoDia
  METHODS = Pagamento.payment_methods.keys.freeze

  attr_reader :date

  def initialize(date)
    @date = date
  end

  def closings
    @closings ||= FechamentoDeTurno.closed_on(date).includes(:user, :closed_by).order(:closed_at).to_a
  end

  # { "cash" => 10, "debit" => 0, ... } somado em todos os fechamentos
  def totals
    @totals ||= METHODS.index_with { |method| closings.sum { |closing| closing.expected(method) } }
  end

  def total
    totals.values.sum
  end

  def counted_cash
    closings.filter_map(&:counted_cash).sum
  end

  # Soma das sobras e faltas dos turnos contados (positiva: sobra)
  def cash_difference
    closings.filter_map(&:cash_difference).sum
  end

  # Turnos fechados pelo sistema, sem contagem do dinheiro
  def uncounted_count
    closings.count(&:uncounted?)
  end

  def receipts_count
    closings.sum(&:receipts_count)
  end

  # { parking: { "cash" => 10, ... }, monthly: {...}, other: {...} } do dia todo
  def totals_by_source
    @totals_by_source ||= RecebimentosDoTurno::SOURCES.index_with do |source|
      METHODS.index_with do |method|
        closings.sum { |closing| closing.receipts.totals_by_source[source].fetch(method, 0) }
      end
    end
  end

  def corrections_count
    closings.sum { |closing| closing.receipts.corrections.count }
  end

  # Turnos em aberto com recebimentos (só no dia de hoje)
  def open_shifts
    return [] unless date == Date.current

    @open_shifts ||= Usuario.active.order(:name).map { |user| FechamentoDeTurno.open_for(user) }
      .select { |shift| shift.receipts.count.positive? }
  end
end
