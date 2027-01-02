# Lançamentos de cartão de um extrato da Caixa em txt. As colunas são separadas
# por ";" e a primeira linha tem os nomes:
#
#   "Conta";"Data_Mov";"Nr_Doc";"Historico";"Valor";"Deb_Cred"
#   "0123";"20250502";"006725";"AZCX MC CD";"1553.37";"C"
#
# Só interessa o histórico "AZCX <bandeira> <CD ou CC>" (débito ou crédito); o
# resto é ignorado. O número da conta não é guardado.
class ExtratoDeCartao
  COLUMNS = %w[ Data_Mov Historico Valor Deb_Cred ].freeze
  CARD_PREFIX = "AZCX"
  CARD_HISTORY = /\A#{CARD_PREFIX} (\w+) (CD|CC)\z/
  METHODS = { "CD" => "debit", "CC" => "credit" }.freeze

  # entries: todos os de cartão, na ordem do arquivo. unrecognized: linhas da
  # maquininha que não são um crédito de bandeira (um estorno, por exemplo).
  attr_reader :entries, :unrecognized, :error

  def initialize(content)
    @entries = []
    @unrecognized = []
    @card_rows = []
    parse(decode(content))
    calculate unless error
  end

  def valid?
    error.nil?
  end

  # Ainda não importados. Dois lançamentos iguais no mesmo extrato são dois
  # lançamentos: só ficam de fora tantos quantos já existirem no banco.
  def new_entries
    @new_entries ||= begin
      imported = LancamentoDeCartao.where(credited_on: entries.map(&:credited_on).uniq).map(&:statement_key).tally
      entries.reject do |entry|
        count = imported.fetch(entry.statement_key, 0)
        imported[entry.statement_key] = count - 1
        count.positive?
      end
    end
  end

  # Grava os novos e devolve a lista. Procura os repetidos dentro da transação,
  # para duas confirmações seguidas não gravarem em dobro.
  def import!(user)
    LancamentoDeCartao.transaction do
      @new_entries = nil
      new_entries.each { |entry| entry.update!(user: user) }
    end
  end

  # Só as linhas de cartão, sem a conta: vai da conferência para a confirmação
  def card_content
    [ COLUMNS, *@card_rows ].map { |row| row.join(";") }.join("\n")
  end

  private
    def decode(content)
      text = content.to_s.dup.force_encoding(Encoding::UTF_8)
      text = text.force_encoding(Encoding::ISO_8859_1).encode(Encoding::UTF_8) unless text.valid_encoding?
      text.delete_prefix("\uFEFF")
    end

    def parse(text)
      header, *lines = text.lines.map { |line| line.strip.split(";", -1).map { |value| value.delete('"').strip } }
      positions = COLUMNS.map { |name| header&.index(name) }
      return fail_with(:invalid_format) if positions.any?(&:nil?)

      lines.each.with_index(2) do |values, number|
        next if values.all?(&:blank?)
        return fail_with(:invalid_line, number: number) if values.size != header.size

        row = values.values_at(*positions)
        next unless row[1].start_with?(CARD_PREFIX)

        add_card_row(row) || (return fail_with(:invalid_line, number: number))
      end
      fail_with(:no_entries) if entries.empty?
    end

    def add_card_row(row)
      date, history, amount, direction = row
      credited_on = parse_date(date)
      return unless credited_on && amount.match?(/\A\d{1,8}\.\d{2}\z/) && amount.to_d.positive?

      @card_rows << row
      if direction == "C" && (match = history.match(CARD_HISTORY))
        entries << LancamentoDeCartao.new(credited_on: credited_on, net_amount: amount.to_d,
                                          brand: match[1], payment_method: METHODS.fetch(match[2]))
      else
        unrecognized << { credited_on: credited_on, history: history, amount: amount.to_d, direction: direction }
      end
      true
    end

    def parse_date(text)
      Date.strptime(text, "%Y%m%d") if text.match?(/\A\d{8}\z/)
    rescue Date::Error
      nil
    end

    def calculate
      rates = TaxaDeCartao.where(payment_method: LancamentoDeCartao::METHODS).index_by(&:payment_method)
      missing = entries.map(&:payment_method).uniq - rates.keys
      return fail_with(:missing_rate, method: Pagamento.human_payment_method(missing.first)) if missing.any?

      entries.each { |entry| entry.calculate_from(rates[entry.payment_method]) }
    end

    def fail_with(key, **values)
      @error = I18n.t("lancamentos_de_cartao.errors.#{key}", **values)
    end
end
