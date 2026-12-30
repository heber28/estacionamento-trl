# Relatório de um convênio: os veículos que saíram com ele entre duas datas
# (inclusive), o tempo abonado, o valor dele e o que os clientes pagaram. O convênio só é
# informado na saída; veículos ainda no pátio não entram.
class RelatorioDeConvenio
  attr_reader :agreement, :from, :to

  def initialize(agreement, from:, to:)
    @agreement = agreement
    @from, @to = [ from, to ].minmax
  end

  def tickets
    @tickets ||= agreement.tickets.checked_out
      .where(exited_at: from.beginning_of_day..to.end_of_day)
      .includes(:price_table).order(:exited_at, :id).to_a
  end

  # Soma em minutos inteiros, como cada linha é mostrada
  def free_minutes
    tickets.sum { |ticket| ticket.agreement_used_minutes.to_i }
  end

  def stay_minutes
    tickets.sum { |ticket| ticket.duration_minutes.to_i }
  end

  # Soma do valor do tempo abonado, já arredondado em cada ticket
  def free_value
    tickets.sum(&:agreement_value)
  end

  def paid
    tickets.sum(&:amount)
  end
end
