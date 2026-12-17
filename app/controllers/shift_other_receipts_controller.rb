# Correção dos outros recebimentos de um turno, aberto ou fechado: o admin
# altera ou exclui. Tudo fica registrado em ShiftCorrection.
class ShiftOtherReceiptsController < ApplicationController
  include MoneyParams

  before_action :require_admin
  before_action :set_other_receipt

  def edit
  end

  def update
    attributes = params.fetch(:other_receipt, {}).permit(:receipt_type, :document_number, :description, :payment_method).to_h
    amount = parse_money(params.dig(:other_receipt, :amount))

    if amount == :invalid
      @other_receipt.errors.add(:amount, :not_a_number)
    elsif ShiftCorrection.change_receipt(@other_receipt, attributes.merge(amount: amount),
                                         admin: current_user, reason: params[:reason])
      return redirect_to shift_path_for(@other_receipt.user, @other_receipt.received_at),
        notice: t("shift_corrections.receipt_updated", amount: helpers.number_to_currency(@other_receipt.amount))
    end

    render :edit, status: :unprocessable_content
  end

  def destroy
    if ShiftCorrection.remove_receipt(@other_receipt, admin: current_user, reason: params[:reason])
      redirect_to shift_path_for(@other_receipt.user, @other_receipt.received_at), status: :see_other,
        notice: t("shift_corrections.receipt_removed", amount: helpers.number_to_currency(@other_receipt.amount))
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_other_receipt
      @other_receipt = OtherReceipt.find(params.expect(:id))
    end
end
