# Importa mensalistas e veículos do sistema antigo (Oracle 8.1.7, só leitura).
# Sem GRAVAR=1, apenas simula. Mostra só contagens e IDs antigos.
#
#   read -rs ORACLE_PASSWORD && export ORACLE_PASSWORD
#   export ORACLE_DRIVER=/media/sf_heber/classes12.zip
#   bin/rails runner script/sistema_antigo/importar_mensalistas.rb            # simula
#   GRAVAR=1 bin/rails runner script/sistema_antigo/importar_mensalistas.rb   # grava
require "open3"

env = {
  "ORACLE_URL" => ENV.fetch("ORACLE_URL", "jdbc:oracle:thin:@10.6.1.20:1521:trlora"),
  "ORACLE_USER" => ENV.fetch("ORACLE_USER", "TRL"),
  "ORACLE_PASSWORD" => ENV.fetch("ORACLE_PASSWORD")
}
output, status = Open3.capture2(env, "java", "-cp", ENV.fetch("ORACLE_DRIVER"),
                                Rails.root.join("script/sistema_antigo/ExportarMensalistas.java").to_s)
lines = output.force_encoding("UTF-8").split("\n")
abort "A leitura do Oracle falhou ou veio incompleta." unless status.success? && lines.pop == "FIM"

rows = lines.map { |line| line.split("\u001f", -1) }.group_by(&:shift)
date = ->(text) { Date.iso8601(text) if text.present? }
customers = rows.fetch("M", []).map do |*data, due|
  ImportacaoDeMensalistas::Cliente.new(Integer(data.shift), *data, date.(due))
end
vehicles = rows.fetch("V", []).map do |id, customer_id, plate, model|
  ImportacaoDeMensalistas::Veiculo.new(Integer(id), customer_id.presence&.to_i, plate, model)
end
usage = rows.fetch("U", []).map do |id, last_used_on, last_payment|
  ImportacaoDeMensalistas::Uso.new(Integer(id), date.(last_used_on), last_payment.split("|").last&.to_d)
end
abort "O Oracle não devolveu mensalistas." if customers.empty?

dry_run = ENV["GRAVAR"] != "1"
result = ImportacaoDeMensalistas.new(customers:, vehicles:, usage:).run(dry_run:)

show = proc { |name, ids| puts "  #{name}: #{ids.size}  [#{ids.join(', ')}]" }
puts dry_run ? "SIMULAÇÃO: nada foi gravado." : "GRAVADO no banco #{Rails.env}."
puts "Sistema antigo: #{customers.size} mensalistas, #{vehicles.size} veículos"
puts "Novos: #{result.created.size} | Atualizados: #{result.updated.size} | " \
     "De fora: #{result.skipped.size} | Com problema: #{result.problems.values.flatten.uniq.size}"
show.("De fora (vencidos há mais de 60 dias e sem uso há 90)", result.skipped)
puts "PROBLEMAS (não entram até corrigir)"
result.problems.each(&show)
puts "AVISOS"
result.notices.each(&show)
