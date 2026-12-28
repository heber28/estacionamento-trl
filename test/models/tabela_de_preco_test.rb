require "test_helper"

class TabelaDePrecoTest < ActiveSupport::TestCase
  setup do
    @table = tabelas_de_preco(:current)          # tolerância 15, R$10 1ª hora, R$5/h, diária R$40
    @fractional = tabelas_de_preco(:alternative) # tolerância 10, R$5 1ª hora, R$2 a cada 30 min, sem diária
  end

  test "fixtures are valid" do
    assert @table.valid?
    assert @fractional.valid?
    assert tabelas_de_preco(:old).valid?
  end

  test "requires name" do
    @table.name = ""
    assert_not @table.valid?
    assert @table.errors.of_kind?(:name, :blank)
  end

  test "periods must be positive integers" do
    @table.first_period_minutes = 0
    @table.additional_period_minutes = 1.5
    assert_not @table.valid?
    assert @table.errors.of_kind?(:first_period_minutes, :greater_than)
    assert @table.errors.of_kind?(:additional_period_minutes, :not_an_integer)
  end

  test "prices cannot be negative" do
    @table.first_period_price = -1
    @table.daily_price = 0
    assert_not @table.valid?
    assert @table.errors.of_kind?(:first_period_price, :greater_than_or_equal_to)
    assert @table.errors.of_kind?(:daily_price, :greater_than)
  end

  test "current is the active table" do
    assert_equal @table, TabelaDePreco.current
  end

  test "activating a table deactivates the previous one" do
    @fractional.update!(active: true)

    assert_equal [ @fractional ], TabelaDePreco.active.to_a
    assert_not @table.reload.active?
  end

  test "creating an active table deactivates the previous one" do
    created = @table.dup
    created.name = "Tabela 2027"
    created.save!

    assert_equal created, TabelaDePreco.current
    assert_not @table.reload.active?
  end

  test "saving the active table keeps it active" do
    @table.update!(first_period_price: 11)
    assert_equal @table, TabelaDePreco.current
  end

  test "free within tolerance" do
    assert_equal 0, @table.price_for(0)
    assert_equal 0, @table.price_for(15)
  end

  test "charges first period right after tolerance" do
    assert_equal 10, @table.price_for(16)
    assert_equal 10, @table.price_for(60)
  end

  test "charges each additional period or fraction" do
    assert_equal 15, @table.price_for(61)
    assert_equal 15, @table.price_for(120)
    assert_equal 20, @table.price_for(121)
    assert_equal 9, @fractional.price_for(100) # 5 + 2 frações de 30 min
  end

  test "rounds partial minutes up" do
    assert_equal 15, @table.price_for(60.2)
  end

  test "daily price caps each 24 hours" do
    assert_equal 40, @table.price_for(10 * 60)       # 10 + 9*5 = 55 → teto 40
    assert_equal 40, @table.price_for(24 * 60)
    assert_equal 50, @table.price_for(24 * 60 + 30)  # 1 diária + 1ª hora
    assert_equal 80, @table.price_for(48 * 60)
  end

  test "without daily price keeps charging periods" do
    assert_equal 5 + 46 * 2, @fractional.price_for(24 * 60)
  end

  test "table in use cannot be destroyed" do
    assert_not @table.destroy
    assert TabelaDePreco.exists?(@table.id)
  end
end
