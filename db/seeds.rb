# Tabela de preços inicial (idempotente)
PriceTable.find_or_create_by!(name: "Tabela padrão") do |table|
  table.assign_attributes(
    tolerance_minutes: 15,
    first_period_minutes: 60, first_period_price: 12,
    additional_period_minutes: 60, additional_period_price: 6,
    daily_price: 50, active: true
  )
end
