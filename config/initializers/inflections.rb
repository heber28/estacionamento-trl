# Plurais em português que o Rails não deduz (ele só acrescenta "s" no final).
# Ligam o modelo à tabela e ao controller: Sessao, sessoes, SessoesController.
ActiveSupport::Inflector.inflections(:en) do |inflect|
  inflect.irregular "sessao", "sessoes"
  inflect.irregular "mensalista", "mensalistas" # sem isto o Rails deduz "mensalistum"
  inflect.irregular "tabela_de_preco", "tabelas_de_preco"
  inflect.irregular "veiculo_mensalista", "veiculos_mensalistas"
  inflect.irregular "pagamento_mensalista", "pagamentos_mensalistas"
  inflect.irregular "outro_recebimento", "outros_recebimentos"
  inflect.irregular "fechamento_de_turno", "fechamentos_de_turno"
  inflect.irregular "correcao_de_turno", "correcoes_de_turno"
  inflect.irregular "ticket_perdido", "tickets_perdidos"
  inflect.irregular "ticket_do_turno", "tickets_do_turno"
  inflect.irregular "outro_recebimento_do_turno", "outros_recebimentos_do_turno"
  inflect.irregular "deposito_bancario", "depositos_bancarios"
  inflect.irregular "valor_inicial", "valores_iniciais"
  inflect.irregular "lancamento_de_cartao", "lancamentos_de_cartao"
  inflect.irregular "taxa_de_cartao", "taxas_de_cartao"
  inflect.irregular "termo_de_retirada", "termos_de_retirada"
end
