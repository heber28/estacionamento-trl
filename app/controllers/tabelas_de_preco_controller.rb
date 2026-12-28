class TabelasDePrecoController < ApplicationController
  before_action :require_admin, except: %i[ index show ]
  before_action :set_price_table, only: %i[ show edit update destroy ]

  def index
    @price_tables = TabelaDePreco.ordered
  end

  def show
  end

  def new
    @price_table = TabelaDePreco.new
  end

  def edit
  end

  def create
    @price_table = TabelaDePreco.new(price_table_params)

    if @price_table.save
      redirect_to @price_table, notice: t("tabelas_de_preco.created")
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @price_table.update(price_table_params)
      redirect_to @price_table, notice: t("tabelas_de_preco.updated"), status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @price_table.destroy
      redirect_to tabelas_de_preco_path, notice: t("tabelas_de_preco.destroyed"), status: :see_other
    else
      redirect_to @price_table, alert: t("tabelas_de_preco.in_use"), status: :see_other
    end
  end

  private
    def set_price_table
      @price_table = TabelaDePreco.find(params.expect(:id))
    end

    def price_table_params
      params.expect(tabela_de_preco: [ :name, :tolerance_minutes, :first_period_minutes, :first_period_price,
                                   :additional_period_minutes, :additional_period_price, :daily_price, :active ])
    end
end
