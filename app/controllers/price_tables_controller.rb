class PriceTablesController < ApplicationController
  before_action :require_admin, except: %i[ index show ]
  before_action :set_price_table, only: %i[ show edit update destroy ]

  def index
    @price_tables = PriceTable.ordered
  end

  def show
  end

  def new
    @price_table = PriceTable.new
  end

  def edit
  end

  def create
    @price_table = PriceTable.new(price_table_params)

    if @price_table.save
      redirect_to @price_table, notice: t("price_tables.created")
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @price_table.update(price_table_params)
      redirect_to @price_table, notice: t("price_tables.updated"), status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @price_table.destroy
      redirect_to price_tables_path, notice: t("price_tables.destroyed"), status: :see_other
    else
      redirect_to @price_table, alert: t("price_tables.in_use"), status: :see_other
    end
  end

  private
    def set_price_table
      @price_table = PriceTable.find(params.expect(:id))
    end

    def price_table_params
      params.expect(price_table: [ :name, :tolerance_minutes, :first_period_minutes, :first_period_price,
                                   :additional_period_minutes, :additional_period_price, :daily_price, :active ])
    end
end
