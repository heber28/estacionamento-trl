# Simula a importação de mensalistas e veículos do sistema antigo (Oracle 8.1.7).
# Não grava em nenhum dos bancos e mostra só contagens e IDs antigos.
#
#   read -rs ORACLE_PASSWORD && export ORACLE_PASSWORD
#   ORACLE_DRIVER=/media/sf_heber/classes12.zip bin/rails runner script/sistema_antigo/simular_mensalistas.rb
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
customers = rows.fetch("M", []).map { |r| %i[id type active blocked name cpf phone mobile due].zip(r).to_h }
vehicles = rows.fetch("V", []).map { |r| %i[id customer_id plate model].zip(r).to_h }

plate_of = ->(vehicle) { VeiculoMensalista.normalize_value_for(:plate, vehicle[:plate]) }
vehicles_by_customer = vehicles.group_by { |v| v[:customer_id] }
by_plate = vehicles.group_by(&plate_of)
by_cpf = customers.group_by { |c| Cpf.normalize(c[:cpf]) }.except("")

problems = Hash.new { |hash, key| hash[key] = [] }
notices = Hash.new { |hash, key| hash[key] = [] }

ActiveRecord::Base.while_preventing_writes do
  customers.each do |c|
    own = vehicles_by_customer.fetch(c[:id], [])
    # Valor e início não existem no cadastro antigo: valores fictícios, só para validar o resto.
    record = Mensalista.new(name: c[:name], cpf: c[:cpf], phone: c[:phone].presence || c[:mobile],
                            monthly_fee: 1, started_on: Date.current, due_day: c[:due].to_s[8, 2],
                            active: c[:active] == "A")
    own.each { |v| record.vehicles.build(plate: v[:plate], description: v[:model]) }
    record.valid?
    record.errors.details.each do |field, details|
      details.each { |d| problems["#{field}: #{d[:error]}"] |= [ c[:id] ] }
    end

    cpf = Cpf.normalize(c[:cpf])
    problems["CPF repetido no sistema antigo"] << c[:id] if by_cpf.fetch(cpf, []).size > 1
    shared = own.any? { |v| by_plate[plate_of.(v)].map { |o| o[:customer_id] }.uniq.size > 1 }
    problems["placa também em outro mensalista antigo"] << c[:id] if shared

    notices["sem CPF"] << c[:id] if cpf.empty?
    notices["sem telefone"] << c[:id] if record.phone.nil?
    notices["inativo"] << c[:id] unless record.active
    notices["bloqueado"] << c[:id] if c[:blocked] == "S"
    notices["vencido há mais de 60 dias"] << c[:id] if c[:due].present? && Date.parse(c[:due]) < 60.days.ago.to_date
  end
end

bad = problems.values.flatten.uniq
show = ->(title, groups) do
  puts "\n#{title}"
  groups.sort_by { |_, ids| -ids.size }.each { |name, ids| puts "  #{name}: #{ids.size}  [#{ids.join(', ')}]" }
end

puts "Banco novo (#{Rails.env}): #{Mensalista.count} mensalistas, #{VeiculoMensalista.count} veículos"
puts "Sistema antigo: #{customers.size} mensalistas, #{vehicles.size} veículos"
puts "Entrariam: #{customers.size - bad.size} | Com problema: #{bad.size}"
customers.group_by { |c| c[:type] }.sort.each do |type, list|
  puts "  tipo #{type}: #{list.size}, com problema #{list.count { |c| bad.include?(c[:id]) }}"
end
puts "Veículos por mensalista: #{customers.map { |c| vehicles_by_customer.fetch(c[:id], []).size }.tally.sort.to_h}"
show.("PROBLEMAS (um mensalista pode ter mais de um)", problems)
show.("AVISOS (não impedem)", notices)
