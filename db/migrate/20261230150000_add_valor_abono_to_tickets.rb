class AddValorAbonoToTickets < ActiveRecord::Migration[8.1]
  # Models próprios, com o cálculo da época, para não depender do código do app
  class Tabela < ActiveRecord::Base
    self.table_name = "tabelas_de_preco"

    def preco(minutos)
      minutos = minutos.ceil
      return 0.to_d if minutos <= minutos_tolerancia
      return periodos(minutos) unless valor_diaria

      dias, resto = minutos.divmod(24 * 60)
      dias * valor_diaria + [ periodos(resto), valor_diaria ].min
    end

    def periodos(minutos)
      return 0.to_d if minutos <= 0

      extras = ([ minutos - minutos_primeiro_periodo, 0 ].max.to_f / minutos_periodo_adicional).ceil
      valor_primeiro_periodo + extras * valor_periodo_adicional
    end
  end

  class TicketComConvenio < ActiveRecord::Base
    self.table_name = "tickets"
    belongs_to :tabela, class_name: "AddValorAbonoToTickets::Tabela", foreign_key: :tabela_de_preco_id
  end

  def up
    # Valor do tempo abonado pelo convênio, gravado na saída (nulo sem convênio)
    add_column :tickets, :valor_abono, :decimal, precision: 10, scale: 2

    # Saídas anteriores: calcula com os preços atuais da tabela de cada ticket
    TicketComConvenio.reset_column_information
    TicketComConvenio.where.not(convenio_id: nil).where.not(saida_em: nil).includes(:tabela).find_each do |ticket|
      permanencia = [ (ticket.saida_em - ticket.entrada_em) / 60.0, 0 ].max
      abonados = [ permanencia, ticket.minutos_abonados ].compact.min
      ticket.update_columns(valor_abono: (ticket.tabela.preco(abonados) * BigDecimal("0.30")).round(2))
    end
  end

  def down
    remove_column :tickets, :valor_abono
  end
end
