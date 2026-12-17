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

ActiveRecord::Schema[8.1].define(version: 2026_12_17_120000) do
  create_table "agreements", force: :cascade do |t|
    t.string "company_name", null: false
    t.integer "free_minutes", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_name"], name: "index_agreements_on_company_name", unique: true
  end

  create_table "monthly_customers", force: :cascade do |t|
    t.string "name", null: false
    t.string "cpf"
    t.string "phone"
    t.decimal "monthly_fee", precision: 10, scale: 2, null: false
    t.integer "due_day", null: false
    t.text "notes"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "started_on", null: false
    t.index ["cpf"], name: "index_monthly_customers_on_cpf", unique: true
    t.index ["name"], name: "index_monthly_customers_on_name"
  end

  create_table "monthly_payments", force: :cascade do |t|
    t.integer "monthly_customer_id", null: false
    t.integer "user_id", null: false
    t.date "reference_month", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.integer "payment_method", null: false
    t.datetime "paid_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["monthly_customer_id", "reference_month"], name: "idx_on_monthly_customer_id_reference_month_c458c9d5a6", unique: true
    t.index ["monthly_customer_id"], name: "index_monthly_payments_on_monthly_customer_id"
    t.index ["paid_at"], name: "index_monthly_payments_on_paid_at"
    t.index ["user_id"], name: "index_monthly_payments_on_user_id"
  end

  create_table "monthly_vehicles", force: :cascade do |t|
    t.integer "monthly_customer_id", null: false
    t.string "plate", null: false
    t.string "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["monthly_customer_id"], name: "index_monthly_vehicles_on_monthly_customer_id"
    t.index ["plate"], name: "index_monthly_vehicles_on_plate", unique: true
  end

  create_table "other_receipts", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "description", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.datetime "received_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "payment_method", null: false
    t.integer "receipt_type"
    t.string "document_number"
    t.index ["received_at"], name: "index_other_receipts_on_received_at"
    t.index ["user_id"], name: "index_other_receipts_on_user_id"
  end

  create_table "payments", force: :cascade do |t|
    t.integer "ticket_id", null: false
    t.integer "payment_method", null: false
    t.decimal "amount", precision: 10, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "tendered", precision: 10, scale: 2
    t.index ["ticket_id", "payment_method"], name: "index_payments_on_ticket_id_and_payment_method", unique: true
  end

  create_table "price_tables", force: :cascade do |t|
    t.string "name", null: false
    t.integer "tolerance_minutes", default: 0, null: false
    t.integer "first_period_minutes", default: 60, null: false
    t.decimal "first_period_price", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "additional_period_minutes", default: 60, null: false
    t.decimal "additional_period_price", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "daily_price", precision: 10, scale: 2
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_price_tables_on_single_active", unique: true, where: "active = 1"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "shift_closings", force: :cascade do |t|
    t.integer "user_id", null: false
    t.datetime "opened_at"
    t.datetime "closed_at", null: false
    t.decimal "expected_cash", precision: 10, scale: 2, null: false
    t.decimal "expected_debit", precision: 10, scale: 2, null: false
    t.decimal "expected_credit", precision: 10, scale: 2, null: false
    t.decimal "expected_pix", precision: 10, scale: 2, null: false
    t.decimal "counted_cash", precision: 10, scale: 2, null: false
    t.integer "receipts_count", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "closed_by_id", null: false
    t.index ["closed_at"], name: "index_shift_closings_on_closed_at"
    t.index ["closed_by_id"], name: "index_shift_closings_on_closed_by_id"
    t.index ["user_id", "closed_at"], name: "index_shift_closings_on_user_id_and_closed_at", unique: true
    t.index ["user_id"], name: "index_shift_closings_on_user_id"
  end

  create_table "shift_corrections", force: :cascade do |t|
    t.integer "admin_id", null: false
    t.integer "operator_id", null: false
    t.integer "ticket_id"
    t.integer "kind", null: false
    t.string "reason", null: false
    t.datetime "received_at", null: false
    t.json "before_data"
    t.json "after_data"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "other_receipt_id"
    t.index ["admin_id"], name: "index_shift_corrections_on_admin_id"
    t.index ["operator_id", "received_at"], name: "index_shift_corrections_on_operator_id_and_received_at"
  end

  create_table "tickets", force: :cascade do |t|
    t.integer "price_table_id", null: false
    t.datetime "entered_at", null: false
    t.datetime "exited_at"
    t.decimal "amount", precision: 10, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "entry_user_id"
    t.integer "exit_user_id"
    t.decimal "amount_due", precision: 10, scale: 2
    t.string "discount_reason"
    t.integer "agreement_id"
    t.integer "agreement_free_minutes"
    t.integer "monthly_customer_id"
    t.boolean "lost", default: false, null: false
    t.index ["agreement_id"], name: "index_tickets_on_agreement_id"
    t.index ["entered_at"], name: "index_tickets_on_entered_at"
    t.index ["entry_user_id"], name: "index_tickets_on_entry_user_id"
    t.index ["exit_user_id"], name: "index_tickets_on_exit_user_id"
    t.index ["exited_at"], name: "index_tickets_on_exited_at"
    t.index ["monthly_customer_id"], name: "index_tickets_on_monthly_customer_id"
    t.index ["price_table_id"], name: "index_tickets_on_price_table_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "username", null: false
    t.string "password_digest", null: false
    t.integer "role", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "monthly_payments", "monthly_customers"
  add_foreign_key "monthly_payments", "users"
  add_foreign_key "monthly_vehicles", "monthly_customers"
  add_foreign_key "other_receipts", "users"
  add_foreign_key "payments", "tickets"
  add_foreign_key "sessions", "users"
  add_foreign_key "shift_closings", "users"
  add_foreign_key "shift_closings", "users", column: "closed_by_id"
  add_foreign_key "shift_corrections", "users", column: "admin_id"
  add_foreign_key "shift_corrections", "users", column: "operator_id"
  add_foreign_key "tickets", "agreements"
  add_foreign_key "tickets", "monthly_customers"
  add_foreign_key "tickets", "price_tables"
  add_foreign_key "tickets", "users", column: "entry_user_id"
  add_foreign_key "tickets", "users", column: "exit_user_id"
end
