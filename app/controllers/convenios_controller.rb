class ConveniosController < ApplicationController
  before_action :require_admin
  before_action :set_agreement, only: %i[ edit update report ]

  def index
    @agreements = Convenio.ordered
    @company_query = params[:empresa].to_s.squish
    @agreements = @agreements.select { |agreement| agreement.company_name_matches?(@company_query) } if @company_query.present?
  end

  def new
    @agreement = Convenio.new
  end

  def create
    @agreement = Convenio.new(agreement_params)

    if @agreement.save
      redirect_to convenios_path, notice: t("convenios.created", name: @agreement.company_name)
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @agreement.update(agreement_params)
      redirect_to convenios_path, notice: t("convenios.updated", name: @agreement.company_name), status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  # Veículos que saíram com o convênio num período (por padrão, o mês atual)
  def report
    to = parse_date(params[:to]) || Date.current
    from = parse_date(params[:from]) || to.beginning_of_month
    @report = RelatorioDeConvenio.new(@agreement, from: from, to: to)
  end

  private
    def set_agreement
      @agreement = Convenio.find(params.expect(:id))
    end

    def agreement_params
      params.expect(convenio: [ :company_name, :free_minutes, :unlimited, :active ])
    end

    def parse_date(value)
      Date.iso8601(value) if value.present?
    rescue Date::Error
      nil
    end
end
