# Mensalidades de um mensalista: histórico, recebimento e estorno.
class PagamentosMensalistasController < ApplicationController
  before_action :set_monthly_customer
  before_action :require_admin, only: :destroy

  def index
    load_payments
    @payment = @monthly_customer.payments.build(amount: @monthly_customer.monthly_fee)
  end

  def create
    @payment = @monthly_customer.receive_payment(amount: payment_params[:amount],
      payment_method: payment_params[:payment_method], user: current_user)

    if @payment.persisted?
      redirect_to mensalista_pagamentos_path(@monthly_customer),
        notice: t("pagamentos_mensalistas.created", month: l(@payment.reference_month, format: :month_year),
                                               name: @monthly_customer.name)
    else
      @monthly_customer.payments.reset
      load_payments
      render :index, status: :unprocessable_content
    end
  end

  def destroy
    payment = @monthly_customer.payments.find(params.expect(:id))

    if FechamentoDeTurno.covers?(payment.user, payment.paid_at)
      redirect_to mensalista_pagamentos_path(@monthly_customer), status: :see_other,
        alert: t("fechamentos_de_turno.receipt_closed", name: payment.user.name)
    elsif payment.latest?
      payment.destroy!
      redirect_to mensalista_pagamentos_path(@monthly_customer), status: :see_other,
        notice: t("pagamentos_mensalistas.destroyed", month: l(payment.reference_month, format: :month_year))
    else
      redirect_to mensalista_pagamentos_path(@monthly_customer), status: :see_other,
        alert: t("pagamentos_mensalistas.not_latest")
    end
  end

  private
    def set_monthly_customer
      @monthly_customer = Mensalista.find(params.expect(:mensalista_id))
    end

    def load_payments
      @payments = @monthly_customer.payments.includes(:user).reorder(reference_month: :desc)
      @last_closed_at = FechamentoDeTurno.last_closed_at_by_user
    end

    def payment_params
      params.expect(pagamento_mensalista: [ :amount, :payment_method ])
    end
end
