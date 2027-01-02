require "open3"

# Lê mensalistas, veículos e uso do sistema antigo (Oracle 8.1.7, só leitura), por um
# programa Java, porque só o driver da época (classes12.zip) fala com esse Oracle.
#
# Configuração em variáveis ORACLE_* ou em `oracle:` nas credenciais do Rails:
# password (obrigatória), user, url e driver.
class LeituraDoSistemaAntigo
  Erro = Class.new(StandardError)

  PROGRAM = Rails.root.join("script/sistema_antigo/ExportarMensalistas.java").to_s
  DEFAULTS = {
    url: "jdbc:oracle:thin:@10.6.1.20:1521:trlora",
    user: "TRL",
    driver: Rails.root.join("storage/oracle/classes12.zip").to_s
  }.freeze
  TIME_LIMIT = 300 # segundos, para uma conexão travada não prender a fila

  def self.setting(name)
    ENV["ORACLE_#{name.upcase}"].presence || Rails.application.credentials.dig(:oracle, name).presence || DEFAULTS[name]
  end

  def self.configured?
    setting(:password).present?
  end

  # Argumentos para ImportacaoDeMensalistas.
  def self.run
    driver = setting(:driver)
    raise Erro, "Driver do Oracle não encontrado em #{driver}." unless File.exist?(driver)

    env = %i[url user password].to_h { |name| [ "ORACLE_#{name.upcase}", setting(name) ] }
    output, status = Open3.capture2(env, "timeout", TIME_LIMIT.to_s, "java", "-cp", driver, PROGRAM)
    raise Erro, "A leitura do Oracle falhou." unless status.success?

    parse(output)
  end

  def self.parse(output)
    lines = output.dup.force_encoding("UTF-8").split("\n")
    raise Erro, "A leitura do Oracle veio incompleta." unless lines.pop == "FIM"

    rows = lines.map { |line| line.split("\u001f", -1) }.group_by(&:shift)
    raise Erro, "O Oracle não devolveu mensalistas." if rows["M"].blank?

    date = ->(text) { Date.iso8601(text) if text.present? }
    {
      customers: rows["M"].map { |id, *data, due| ImportacaoDeMensalistas::Cliente.new(Integer(id), *data, date.(due)) },
      vehicles: rows.fetch("V", []).map do |id, customer_id, plate, model|
        ImportacaoDeMensalistas::Veiculo.new(Integer(id), customer_id.presence&.to_i, plate, model)
      end,
      usage: rows.fetch("U", []).map do |id, last_used_on, last_payment|
        ImportacaoDeMensalistas::Uso.new(Integer(id), date.(last_used_on), last_payment.split("|").last&.to_d)
      end
    }
  end
end
