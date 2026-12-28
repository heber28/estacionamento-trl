# Tabela de preços inicial (idempotente)
TabelaDePreco.find_or_create_by!(name: "Tabela padrão") do |table|
  table.assign_attributes(
    tolerance_minutes: 15,
    first_period_minutes: 60, first_period_price: 12,
    additional_period_minutes: 60, additional_period_price: 6,
    daily_price: 50, active: true
  )
end

# Primeiro administrador (só se ainda não houver nenhum).
# Em produção a senha precisa vir de ADMIN_PASSWORD.
unless Usuario.admin.exists?
  password = ENV.fetch("ADMIN_PASSWORD") do
    abort "Defina ADMIN_PASSWORD para criar o administrador." if Rails.env.production?
    "trocar123"
  end

  Usuario.create!(name: "Administrador", username: ENV.fetch("ADMIN_USERNAME", "admin"),
               password: password, role: "admin")
  puts "Administrador criado. Troque a senha após o primeiro acesso."
end
