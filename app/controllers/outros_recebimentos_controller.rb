# Outros recebimentos: lançamento e lista do dia. Admin pode cancelar.
class OutrosRecebimentosController < ApplicationController
  include MoneyParams

  before_action :require_admin, only: :destroy

  def index
    @other_receipt = OutroRecebimento.new
    load_receipts
  end

  def create
    @other_receipt = OutroRecebimento.new(receipt_type: params.dig(:outro_recebimento, :receipt_type),
      document_number: params.dig(:outro_recebimento, :document_number),
      description: params.dig(:outro_recebimento, :description),
      payment_method: params.dig(:outro_recebimento, :payment_method), user: current_user)
    amount = parse_money(params.dig(:outro_recebimento, :amount))

    if amount == :invalid
      @other_receipt.errors.add(:amount, :not_a_number)
    else
      @other_receipt.amount = amount
      if @other_receipt.save
        return redirect_to outros_recebimentos_path,
          notice: t("outros_recebimentos.created", amount: helpers.number_to_currency(@other_receipt.amount))
      end
    end

    load_receipts
    render :index, status: :unprocessable_content
  end

  def destroy
    receipt = OutroRecebimento.find(params.expect(:id))

    if FechamentoDeTurno.covers?(receipt.user, receipt.received_at)
      redirect_back_or_to outros_recebimentos_path, status: :see_other,
        alert: t("fechamentos_de_turno.receipt_closed", name: receipt.user.name)
    else
      receipt.destroy!
      redirect_back_or_to outros_recebimentos_path, status: :see_other,
        notice: t("outros_recebimentos.destroyed", description: receipt.label,
                                              amount: helpers.number_to_currency(receipt.amount))
    end
  end

  private
    # Recebimentos de hoje: o operador vê os próprios; o admin, todos.
    def load_receipts
      receipts = OutroRecebimento.received_on(Date.current)
      receipts = receipts.where(user: current_user) unless current_user.admin?
      @other_receipts = receipts.includes(:user).order(received_at: :desc)
      @last_closed_at = FechamentoDeTurno.last_closed_at_by_user
    end
end
