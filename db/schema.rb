# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2027_01_02_150000) do
  create_table "convenios", force: :cascade do |t|
    t.string "empresa", null: false
    t.integer "minutos_abonados"
    t.boolean "ativo", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "sem_limite", default: false, null: false
    t.index ["empresa"], name: "index_convenios_on_empresa", unique: true
  end

  create_table "correcoes_de_turno", force: :cascade do |t|
    t.integer "administrador_id", null: false
    t.integer "operador_id", null: false
    t.integer "ticket_id"
    t.integer "tipo", null: false
    t.string "motivo", null: false
    t.datetime "recebido_em", null: false
    t.json "dados_antes"
    t.json "dados_depois"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "outro_recebimento_id"
    t.index ["administrador_id"], name: "index_correcoes_de_turno_on_administrador_id"
    t.index ["operador_id", "recebido_em"], name: "index_correcoes_de_turno_on_operador_id_and_recebido_em"
  end

  create_table "depositos_bancarios", force: :cascade do |t|
    t.decimal "valor", precision: 10, scale: 2, null: false
    t.date "depositado_em", null: false
    t.text "observacoes"
    t.integer "usuario_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["depositado_em"], name: "index_depositos_bancarios_on_depositado_em"
    t.index ["usuario_id"], name: "index_depositos_bancarios_on_usuario_id"
  end

  create_table "fechamentos_de_turno", force: :cascade do |t|
    t.integer "usuario_id", null: false
    t.datetime "aberto_em"
    t.datetime "fechado_em", null: false
    t.decimal "dinheiro_esperado", precision: 10, scale: 2, null: false
    t.decimal "debito_esperado", precision: 10, scale: 2, null: false
    t.decimal "credito_esperado", precision: 10, scale: 2, null: false
    t.decimal "pix_esperado", precision: 10, scale: 2, null: false
    t.decimal "dinheiro_contado", precision: 10, scale: 2
    t.integer "quantidade_recebimentos", null: false
    t.text "observacoes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "fechado_por_id", null: false
    t.boolean "automatico", default: false, null: false
    t.integer "deposito_bancario_id"
    t.index ["deposito_bancario_id"], name: "index_fechamentos_de_turno_on_deposito_bancario_id"
    t.index ["fechado_em"], name: "index_fechamentos_de_turno_on_fechado_em"
    t.index ["fechado_por_id"], name: "index_fechamentos_de_turno_on_fechado_por_id"
    t.index ["usuario_id", "fechado_em"], name: "index_fechamentos_de_turno_on_usuario_id_and_fechado_em", unique: true
    t.index ["usuario_id"], name: "index_fechamentos_de_turno_on_usuario_id"
  end

  create_table "lancamentos_de_cartao", force: :cascade do |t|
    t.integer "forma_pagamento", null: false
    t.string "bandeira", null: false
    t.date "data_credito", null: false
    t.decimal "valor_bruto", precision: 10, scale: 2, null: false
    t.decimal "taxa_admin", precision: 10, scale: 2, null: false
    t.decimal "valor_liquido", precision: 10, scale: 2, null: false
    t.integer "usuario_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["data_credito"], name: "index_lancamentos_de_cartao_on_data_credito"
    t.index ["usuario_id"], name: "index_lancamentos_de_cartao_on_usuario_id"
  end

  create_table "mensalistas", force: :cascade do |t|
    t.string "nome", null: false
    t.string "cpf"
    t.string "telefone"
    t.decimal "valor_mensalidade", precision: 10, scale: 2, null: false
    t.integer "dia_vencimento", null: false
    t.text "observacoes"
    t.boolean "ativo", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "data_inicio", null: false
    t.boolean "isento", default: false, null: false
    t.integer "id_sistema_antigo"
    t.index ["cpf"], name: "index_mensalistas_on_cpf", unique: true
    t.index ["id_sistema_antigo"], name: "index_mensalistas_on_id_sistema_antigo", unique: true
    t.index ["nome"], name: "index_mensalistas_on_nome"
  end

  create_table "outros_recebimentos", force: :cascade do |t|
    t.integer "usuario_id", null: false
    t.string "descricao", null: false
    t.decimal "valor", precision: 10, scale: 2, null: false
    t.datetime "recebido_em", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "forma_pagamento", null: false
    t.integer "tipo"
    t.string "numero_documento"
    t.index ["recebido_em"], name: "index_outros_recebimentos_on_recebido_em"
    t.index ["usuario_id"], name: "index_outros_recebimentos_on_usuario_id"
  end

  create_table "pagamentos", force: :cascade do |t|
    t.integer "ticket_id", null: false
    t.integer "forma_pagamento", null: false
    t.decimal "valor", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "valor_entregue", precision: 10, scale: 2
    t.date "data_credito"
    t.decimal "valor_taxa_cartao", precision: 10, scale: 2
    t.decimal "valor_liquido", precision: 10, scale: 2
    t.index ["ticket_id", "forma_pagamento"], name: "index_pagamentos_on_ticket_id_and_forma_pagamento", unique: true
  end

  create_table "pagamentos_mensalistas", force: :cascade do |t|
    t.integer "mensalista_id", null: false
    t.integer "usuario_id", null: false
    t.date "mes_referencia", null: false
    t.decimal "valor", precision: 10, scale: 2, null: false
    t.integer "forma_pagamento", null: false
    t.datetime "pago_em", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["mensalista_id", "mes_referencia"], name: "idx_on_mensalista_id_mes_referencia_cf572e1dff", unique: true
    t.index ["mensalista_id"], name: "index_pagamentos_mensalistas_on_mensalista_id"
    t.index ["pago_em"], name: "index_pagamentos_mensalistas_on_pago_em"
    t.index ["usuario_id"], name: "index_pagamentos_mensalistas_on_usuario_id"
  end

  create_table "sessoes", force: :cascade do |t|
    t.integer "usuario_id", null: false
    t.string "endereco_ip"
    t.string "navegador"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["usuario_id"], name: "index_sessoes_on_usuario_id"
  end

  create_table "tabelas_de_preco", force: :cascade do |t|
    t.string "nome", null: false
    t.integer "minutos_tolerancia", default: 0, null: false
    t.integer "minutos_primeiro_periodo", default: 60, null: false
    t.decimal "valor_primeiro_periodo", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "minutos_periodo_adicional", default: 60, null: false
    t.decimal "valor_periodo_adicional", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "valor_diaria", precision: 10, scale: 2
    t.boolean "ativo", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ativo"], name: "index_tabelas_de_preco_on_unica_ativa", unique: true, where: "ativo = 1"
  end

  create_table "taxas_de_cartao", force: :cascade do |t|
    t.integer "forma_pagamento", null: false
    t.decimal "percentual", precision: 6, scale: 4, null: false
    t.integer "dias_para_credito", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["forma_pagamento"], name: "index_taxas_de_cartao_on_forma_pagamento", unique: true
  end

  create_table "termos_de_retirada", force: :cascade do |t|
    t.integer "mensalista_id"
    t.string "placa", null: false
    t.integer "ano", null: false
    t.string "codigo_renavam", null: false
    t.string "nome", null: false
    t.string "endereco", null: false
    t.string "cidade", null: false
    t.string "uf", limit: 2, null: false
    t.string "cpf", null: false
    t.string "telefone", null: false
    t.string "condutor", null: false
    t.string "documento", null: false
    t.integer "diarias", null: false
    t.integer "usuario_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["mensalista_id"], name: "index_termos_de_retirada_on_mensalista_id"
    t.index ["placa"], name: "index_termos_de_retirada_on_placa"
    t.index ["usuario_id"], name: "index_termos_de_retirada_on_usuario_id"
  end

  create_table "tickets", force: :cascade do |t|
    t.integer "tabela_de_preco_id", null: false
    t.datetime "entrada_em", null: false
    t.datetime "saida_em"
    t.decimal "valor", precision: 10, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "usuario_entrada_id"
    t.integer "usuario_saida_id"
    t.decimal "valor_devido", precision: 10, scale: 2
    t.string "motivo_desconto"
    t.integer "convenio_id"
    t.integer "minutos_abonados"
    t.integer "mensalista_id"
    t.boolean "perdido", default: false, null: false
    t.decimal "valor_abono", precision: 10, scale: 2
    t.index ["convenio_id"], name: "index_tickets_on_convenio_id"
    t.index ["entrada_em"], name: "index_tickets_on_entrada_em"
    t.index ["mensalista_id"], name: "index_tickets_on_mensalista_id"
    t.index ["saida_em"], name: "index_tickets_on_saida_em"
    t.index ["tabela_de_preco_id"], name: "index_tickets_on_tabela_de_preco_id"
    t.index ["usuario_entrada_id"], name: "index_tickets_on_usuario_entrada_id"
    t.index ["usuario_saida_id"], name: "index_tickets_on_usuario_saida_id"
  end

  create_table "usuarios", force: :cascade do |t|
    t.string "nome", null: false
    t.string "login", null: false
    t.string "password_digest", null: false
    t.integer "perfil", default: 0, null: false
    t.boolean "ativo", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["login"], name: "index_usuarios_on_login", unique: true
  end

  create_table "valores_iniciais", force: :cascade do |t|
    t.decimal "valor", precision: 10, scale: 2, null: false
    t.date "data", null: false
    t.string "descricao"
    t.integer "usuario_id", null: false
    t.integer "deposito_bancario_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deposito_bancario_id"], name: "index_valores_iniciais_on_deposito_bancario_id"
    t.index ["usuario_id"], name: "index_valores_iniciais_on_usuario_id"
  end

  create_table "veiculos_mensalistas", force: :cascade do |t|
    t.integer "mensalista_id", null: false
    t.string "placa", null: false
    t.string "descricao"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["mensalista_id"], name: "index_veiculos_mensalistas_on_mensalista_id"
    t.index ["placa"], name: "index_veiculos_mensalistas_on_placa", unique: true
  end

  add_foreign_key "correcoes_de_turno", "usuarios", column: "administrador_id"
  add_foreign_key "correcoes_de_turno", "usuarios", column: "operador_id"
  add_foreign_key "depositos_bancarios", "usuarios"
  add_foreign_key "fechamentos_de_turno", "depositos_bancarios"
  add_foreign_key "fechamentos_de_turno", "usuarios"
  add_foreign_key "fechamentos_de_turno", "usuarios", column: "fechado_por_id"
  add_foreign_key "lancamentos_de_cartao", "usuarios"
  add_foreign_key "outros_recebimentos", "usuarios"
  add_foreign_key "pagamentos", "tickets"
  add_foreign_key "pagamentos_mensalistas", "mensalistas"
  add_foreign_key "pagamentos_mensalistas", "usuarios"
  add_foreign_key "sessoes", "usuarios"
  add_foreign_key "termos_de_retirada", "mensalistas"
  add_foreign_key "termos_de_retirada", "usuarios"
  add_foreign_key "tickets", "convenios"
  add_foreign_key "tickets", "mensalistas"
  add_foreign_key "tickets", "tabelas_de_preco"
  add_foreign_key "tickets", "usuarios", column: "usuario_entrada_id"
  add_foreign_key "tickets", "usuarios", column: "usuario_saida_id"
  add_foreign_key "valores_iniciais", "depositos_bancarios"
  add_foreign_key "valores_iniciais", "usuarios"
  add_foreign_key "veiculos_mensalistas", "mensalistas"
end
