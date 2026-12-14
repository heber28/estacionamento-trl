class MonthlyCustomersController < ApplicationController
  before_action :require_admin, except: :index
  before_action :set_monthly_customer, only: %i[ edit update ]

  def index
    @monthly_customers = MonthlyCustomer.ordered.includes(:vehicles, :payments)
    @overdue_count = @monthly_customers.count(&:overdue?)
    @only_overdue = params[:vencidas].present?
    @monthly_customers = @monthly_customers.select(&:overdue?) if @only_overdue
    @name_query = params[:nome].to_s.squish
    @monthly_customers = @monthly_customers.select { |customer| customer.name_matches?(@name_query) } if @name_query.present?
  end

  def new
    @monthly_customer = MonthlyCustomer.new
    @monthly_customer.vehicles.build
  end

  def create
    @monthly_customer = MonthlyCustomer.new(monthly_customer_params)

    if @monthly_customer.save
      redirect_to monthly_customers_path, notice: t("monthly_customers.created", name: @monthly_customer.name)
    else
      @monthly_customer.vehicles.build if @monthly_customer.vehicles.empty?
      render :new, status: :unprocessable_content
    end
  end

  def edit
    @monthly_customer.vehicles.build
  end

  def update
    if @monthly_customer.update(monthly_customer_params)
      redirect_to monthly_customers_path, notice: t("monthly_customers.updated", name: @monthly_customer.name), status: :see_other
    else
      @monthly_customer.vehicles.build if @monthly_customer.vehicles.none?(&:new_record?)
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_monthly_customer
      @monthly_customer = MonthlyCustomer.find(params.expect(:id))
    end

    def monthly_customer_params
      params.expect(monthly_customer: [
        :name, :cpf, :phone, :monthly_fee, :due_day, :started_on, :notes, :active,
        vehicles_attributes: [ [ :id, :plate, :description, :_destroy ] ]
      ])
    end
end
