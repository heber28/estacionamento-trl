# Importa mensalistas e veículos do sistema antigo (Oracle 8.1.7, só leitura).
# Sem GRAVAR=1, apenas simula. Mostra só contagens e IDs antigos.
#
#   read -rs ORACLE_PASSWORD && export ORACLE_PASSWORD
#   export ORACLE_DRIVER=/media/sf_heber/classes12.zip
#   bin/rails runner script/sistema_antigo/importar_mensalistas.rb            # simula
#   GRAVAR=1 bin/rails runner script/sistema_antigo/importar_mensalistas.rb   # grava
abort "Informe a senha em ORACLE_PASSWORD." unless LeituraDoSistemaAntigo.configured?

data = LeituraDoSistemaAntigo.run
dry_run = ENV["GRAVAR"] != "1"
result = ImportacaoDeMensalistas.new(**data).run(dry_run:)

show = proc { |name, ids| puts "  #{name}: #{ids.size}  [#{ids.join(', ')}]" }
puts dry_run ? "SIMULAÇÃO: nada foi gravado." : "GRAVADO no banco #{Rails.env}."
puts "Sistema antigo: #{data[:customers].size} mensalistas, #{data[:vehicles].size} veículos"
puts "Novos: #{result.created.size} | Atualizados: #{result.updated.size} | " \
     "De fora: #{result.skipped.size} | Com problema: #{result.problems.values.flatten.uniq.size}"
show.("De fora (vencidos há mais de 60 dias e sem uso há 90)", result.skipped)
puts "PROBLEMAS (não entram até corrigir)"
result.problems.each(&show)
puts "AVISOS"
result.notices.each(&show)
