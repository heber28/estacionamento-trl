class AgreementsController < ApplicationController
  before_action :require_admin
  before_action :set_agreement, only: %i[ edit update ]

  def index
    @agreements = Agreement.ordered
  end

  def new
    @agreement = Agreement.new
  end

  def create
    @agreement = Agreement.new(agreement_params)

    if @agreement.save
      redirect_to agreements_path, notice: t("agreements.created", name: @agreement.company_name)
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @agreement.update(agreement_params)
      redirect_to agreements_path, notice: t("agreements.updated", name: @agreement.company_name), status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_agreement
      @agreement = Agreement.find(params.expect(:id))
    end

    def agreement_params
      params.expect(agreement: [ :company_name, :free_minutes, :active ])
    end
end
