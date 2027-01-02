require "test_helper"
require "fugit"

class ImportacaoDeMensalistasJobTest < ActiveJob::TestCase
  ROWS = [
    [ "M", "4000", "M", "A", "N", "ANA LIMA", "", "", "", "2027-01-15" ],
    [ "V", "1", "4000", "DEF5678", "GOL" ],
    [ "U", "4000", "2027-01-02", "20270102000000000001|72.00" ]
  ].map { |row| row.join("\u001f") }

  # Troca o `java` por um programa que escreve `lines`.
  def with_oracle(lines, password: "segredo")
    Dir.mktmpdir do |dir|
      File.write("#{dir}/saida", lines.map { |line| "#{line}\n" }.join)
      File.write("#{dir}/java", "#!/bin/sh\ncat '#{dir}/saida'\n")
      File.chmod(0o755, "#{dir}/java")
      with_env("PATH" => "#{dir}:#{ENV["PATH"]}", "ORACLE_PASSWORD" => password, "ORACLE_DRIVER" => "#{dir}/saida") { yield }
    end
  end

  def with_env(values)
    before = ENV.to_h.slice(*values.keys)
    values.each { |key, value| ENV[key] = value }
    yield
  ensure
    values.each_key { |key| ENV[key] = before[key] }
  end

  test "imports what the old system returns" do
    travel_to Time.zone.local(2027, 1, 2, 12) do
      with_oracle([ *ROWS, "FIM" ]) { ImportacaoDeMensalistasJob.perform_now }
    end
    customer = Mensalista.find(4000)
    assert_equal [ "ANA LIMA", 72, 15, [ "DEF5678" ] ],
      [ customer.name, customer.monthly_fee, customer.due_day, customer.vehicles.map(&:plate) ]
  end

  test "an incomplete or empty reading changes nothing" do
    assert_no_difference "Mensalista.count" do
      [ ROWS, [ "FIM" ] ].each do |lines|
        with_oracle(lines) { assert_raises(LeituraDoSistemaAntigo::Erro) { ImportacaoDeMensalistasJob.perform_now } }
      end
    end
  end

  test "does nothing without a password" do
    skip "há senha nas credenciais" if Rails.application.credentials.dig(:oracle, :password)
    with_oracle([ *ROWS, "FIM" ], password: nil) do
      assert_no_difference("Mensalista.count") { ImportacaoDeMensalistasJob.perform_now }
    end
  end

  test "is scheduled every hour in production" do
    config = Rails.application.config_for(:recurring, env: "production")[:importacao_de_mensalistas]
    assert_equal ImportacaoDeMensalistasJob, config[:class].constantize
    schedule = Fugit.parse(config[:schedule])
    assert_equal 1.hour, schedule.next_time.to_i - schedule.previous_time.to_i
  end
end
