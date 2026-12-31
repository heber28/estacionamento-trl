# Termos de retirada sem comprovante. Qualquer usuário cadastra e consulta;
# só o admin altera um termo já cadastrado.
class TermosDeRetiradaController < ApplicationController
  before_action :require_admin, only: %i[ edit update ]
  before_action :set_release_term, only: %i[ show edit update ]
  before_action :load_monthly_customers, only: %i[ new create edit update ]

  def index
    @query = params[:busca].to_s.squish
    @release_terms = TermoDeRetirada.recent_first.includes(:user, :monthly_customer)
    @release_terms = @release_terms.select { |term| term.matches?(@query) } if @query.present?
  end

  def show
  end

  def new
    @release_term = TermoDeRetirada.new
  end

  def create
    @release_term = TermoDeRetirada.new(release_term_params)
    @release_term.user = current_user

    if @release_term.save
      redirect_to @release_term, notice: t("termos_de_retirada.created", name: @release_term.name)
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @release_term.update(release_term_params)
      redirect_to @release_term, notice: t("termos_de_retirada.updated", name: @release_term.name), status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_release_term
      @release_term = TermoDeRetirada.find(params.expect(:id))
    end

    def load_monthly_customers
      @monthly_customers = Mensalista.ordered
    end

    def release_term_params
      params.expect(termo_de_retirada: [
        :monthly_customer_id, :plate, :year, :renavam_code, :name, :address, :city, :state,
        :cpf, :phone, :driver, :document, :days_count
      ])
    end
end
