# Mensalidades de um mensalista: histórico, recebimento e estorno.
class MonthlyPaymentsController < ApplicationController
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
      redirect_to monthly_customer_payments_path(@monthly_customer),
        notice: t("monthly_payments.created", month: l(@payment.reference_month, format: :month_year),
                                               name: @monthly_customer.name)
    else
      @monthly_customer.payments.reset
      load_payments
      render :index, status: :unprocessable_content
    end
  end

  def destroy
    payment = @monthly_customer.payments.find(params.expect(:id))

    if ShiftClosing.covers?(payment.user, payment.paid_at)
      redirect_to monthly_customer_payments_path(@monthly_customer), status: :see_other,
        alert: t("shift_closings.receipt_closed", name: payment.user.name)
    elsif payment.latest?
      payment.destroy!
      redirect_to monthly_customer_payments_path(@monthly_customer), status: :see_other,
        notice: t("monthly_payments.destroyed", month: l(payment.reference_month, format: :month_year))
    else
      redirect_to monthly_customer_payments_path(@monthly_customer), status: :see_other,
        alert: t("monthly_payments.not_latest")
    end
  end

  private
    def set_monthly_customer
      @monthly_customer = MonthlyCustomer.find(params.expect(:monthly_customer_id))
    end

    def load_payments
      @payments = @monthly_customer.payments.includes(:user).reorder(reference_month: :desc)
      @last_closed_at = ShiftClosing.last_closed_at_by_user
    end

    def payment_params
      params.expect(monthly_payment: [ :amount, :payment_method ])
    end
end
