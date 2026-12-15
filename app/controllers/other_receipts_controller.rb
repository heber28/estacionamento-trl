# Outros recebimentos: lançamento e lista do dia. Admin pode cancelar.
class OtherReceiptsController < ApplicationController
  include MoneyParams

  before_action :require_admin, only: :destroy

  def index
    @other_receipt = OtherReceipt.new
    load_receipts
  end

  def create
    @other_receipt = OtherReceipt.new(receipt_type: params.dig(:other_receipt, :receipt_type),
      document_number: params.dig(:other_receipt, :document_number),
      description: params.dig(:other_receipt, :description),
      payment_method: params.dig(:other_receipt, :payment_method), user: current_user)
    amount = parse_money(params.dig(:other_receipt, :amount))

    if amount == :invalid
      @other_receipt.errors.add(:amount, :not_a_number)
    else
      @other_receipt.amount = amount
      if @other_receipt.save
        return redirect_to other_receipts_path,
          notice: t("other_receipts.created", amount: helpers.number_to_currency(@other_receipt.amount))
      end
    end

    load_receipts
    render :index, status: :unprocessable_content
  end

  def destroy
    receipt = OtherReceipt.find(params.expect(:id))

    if ShiftClosing.covers?(receipt.user, receipt.received_at)
      redirect_back_or_to other_receipts_path, status: :see_other,
        alert: t("shift_closings.receipt_closed", name: receipt.user.name)
    else
      receipt.destroy!
      redirect_back_or_to other_receipts_path, status: :see_other,
        notice: t("other_receipts.destroyed", description: receipt.label,
                                              amount: helpers.number_to_currency(receipt.amount))
    end
  end

  private
    # Recebimentos de hoje: o operador vê os próprios; o admin, todos.
    def load_receipts
      receipts = OtherReceipt.received_on(Date.current)
      receipts = receipts.where(user: current_user) unless current_user.admin?
      @other_receipts = receipts.includes(:user).order(received_at: :desc)
      @last_closed_at = ShiftClosing.last_closed_at_by_user
    end
end
