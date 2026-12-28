# Passa os nomes das tabelas e colunas para português, sem mexer nos dados.
# O código continua em inglês: cada modelo aponta para a tabela e declara os
# nomes em inglês com alias_attribute. Ficam como estão os nomes que o Rails
# espera (id, created_at, updated_at, password_digest).
class RenameTablesAndColumnsToPortuguese < ActiveRecord::Migration[8.1]
  # tabela => [ novo nome, { coluna => novo nome } ]
  TABLES = {
    "users" => [ "usuarios", {
      "name" => "nome", "username" => "login", "role" => "perfil", "active" => "ativo"
    } ],
    "sessions" => [ "sessoes", {
      "user_id" => "usuario_id", "ip_address" => "endereco_ip", "user_agent" => "navegador"
    } ],
    "agreements" => [ "convenios", {
      "company_name" => "empresa", "free_minutes" => "minutos_abonados", "active" => "ativo"
    } ],
    "price_tables" => [ "tabelas_de_preco", {
      "name" => "nome", "tolerance_minutes" => "minutos_tolerancia",
      "first_period_minutes" => "minutos_primeiro_periodo", "first_period_price" => "valor_primeiro_periodo",
      "additional_period_minutes" => "minutos_periodo_adicional", "additional_period_price" => "valor_periodo_adicional",
      "daily_price" => "valor_diaria", "active" => "ativo"
    } ],
    "monthly_customers" => [ "mensalistas", {
      "name" => "nome", "phone" => "telefone", "monthly_fee" => "valor_mensalidade",
      "due_day" => "dia_vencimento", "notes" => "observacoes", "active" => "ativo", "started_on" => "data_inicio"
    } ],
    "monthly_vehicles" => [ "veiculos_mensalistas", {
      "monthly_customer_id" => "mensalista_id", "plate" => "placa", "description" => "descricao"
    } ],
    "monthly_payments" => [ "pagamentos_mensalistas", {
      "monthly_customer_id" => "mensalista_id", "user_id" => "usuario_id", "reference_month" => "mes_referencia",
      "amount" => "valor", "payment_method" => "forma_pagamento", "paid_at" => "pago_em"
    } ],
    "tickets" => [ "tickets", {
      "price_table_id" => "tabela_de_preco_id", "entered_at" => "entrada_em", "exited_at" => "saida_em",
      "amount" => "valor", "amount_due" => "valor_devido", "entry_user_id" => "usuario_entrada_id",
      "exit_user_id" => "usuario_saida_id", "discount_reason" => "motivo_desconto",
      "agreement_id" => "convenio_id", "agreement_free_minutes" => "minutos_abonados",
      "monthly_customer_id" => "mensalista_id", "lost" => "perdido"
    } ],
    "payments" => [ "pagamentos", {
      "payment_method" => "forma_pagamento", "amount" => "valor", "tendered" => "valor_entregue"
    } ],
    "other_receipts" => [ "outros_recebimentos", {
      "user_id" => "usuario_id", "description" => "descricao", "amount" => "valor", "received_at" => "recebido_em",
      "payment_method" => "forma_pagamento", "receipt_type" => "tipo", "document_number" => "numero_documento"
    } ],
    "shift_closings" => [ "fechamentos_de_turno", {
      "user_id" => "usuario_id", "opened_at" => "aberto_em", "closed_at" => "fechado_em",
      "expected_cash" => "dinheiro_esperado", "expected_debit" => "debito_esperado",
      "expected_credit" => "credito_esperado", "expected_pix" => "pix_esperado",
      "counted_cash" => "dinheiro_contado", "receipts_count" => "quantidade_recebimentos",
      "notes" => "observacoes", "closed_by_id" => "fechado_por_id"
    } ],
    "shift_corrections" => [ "correcoes_de_turno", {
      "admin_id" => "administrador_id", "operator_id" => "operador_id", "kind" => "tipo", "reason" => "motivo",
      "received_at" => "recebido_em", "before_data" => "dados_antes", "after_data" => "dados_depois",
      "other_receipt_id" => "outro_recebimento_id"
    } ]
  }.freeze

  # Índice parcial que garante uma única tabela de preços ativa
  SINGLE_ACTIVE = { "price_tables" => "index_price_tables_on_single_active",
                    "tabelas_de_preco" => "index_tabelas_de_preco_on_unica_ativa" }.freeze

  def up
    TABLES.each { |table, (new_table, columns)| rename_all(table, new_table, columns) }
  end

  def down
    TABLES.each { |table, (new_table, columns)| rename_all(new_table, table, columns.invert) }
  end

  private
    # Usa o RENAME do próprio SQLite, que ajusta as chaves estrangeiras sem
    # copiar a tabela. Os índices são refeitos para também mudarem de nome.
    def rename_all(table, new_table, columns)
      indexes = connection.indexes(table)
      indexes.each { |index| remove_index table, name: index.name }

      columns.each do |column, new_column|
        execute "ALTER TABLE #{quote_table_name(table)} " \
                "RENAME COLUMN #{quote_column_name(column)} TO #{quote_column_name(new_column)}"
      end
      execute "ALTER TABLE #{quote_table_name(table)} RENAME TO #{quote_table_name(new_table)}" if table != new_table
      connection.schema_cache.clear!

      indexes.each do |index|
        options = { unique: index.unique }
        if index.where
          options[:where] = index.where.gsub(/\w+/) { |word| columns.fetch(word, word) }
          options[:name] = SINGLE_ACTIVE.fetch(new_table)
        end
        add_index new_table, index.columns.map { |column| columns.fetch(column, column) }, **options
      end
    end
end
