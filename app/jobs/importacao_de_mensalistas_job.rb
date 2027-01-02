# Atualiza os mensalistas a partir do sistema antigo, de hora em hora (config/recurring.yml).
# Para desligar depois da virada, basta remover a senha do Oracle.
class ImportacaoDeMensalistasJob < ApplicationJob
  def perform
    unless LeituraDoSistemaAntigo.configured?
      return logger.warn("Importação de mensalistas ignorada: senha do Oracle não configurada.")
    end

    result = ImportacaoDeMensalistas.new(**LeituraDoSistemaAntigo.run).run
    logger.info("Importação de mensalistas: #{result.created.size} novos, #{result.updated.size} atualizados, " \
                "#{result.skipped.size} de fora, problemas: #{result.problems.to_h}")
  end
end
