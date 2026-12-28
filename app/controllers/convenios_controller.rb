class ConveniosController < ApplicationController
  before_action :require_admin
  before_action :set_agreement, only: %i[ edit update ]

  def index
    @agreements = Convenio.ordered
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

  private
    def set_agreement
      @agreement = Convenio.find(params.expect(:id))
    end

    def agreement_params
      params.expect(convenio: [ :company_name, :free_minutes, :unlimited, :active ])
    end
end
