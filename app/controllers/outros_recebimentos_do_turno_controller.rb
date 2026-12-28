# Correção dos outros recebimentos de um turno, aberto ou fechado: o admin
# altera ou exclui. Tudo fica registrado em CorrecaoDeTurno.
class OutrosRecebimentosDoTurnoController < ApplicationController
  include MoneyParams

  before_action :require_admin
  before_action :set_other_receipt

  def edit
  end

  def update
    attributes = params.fetch(:outro_recebimento, {}).permit(:receipt_type, :document_number, :description, :payment_method).to_h
    amount = parse_money(params.dig(:outro_recebimento, :amount))

    if amount == :invalid
      @other_receipt.errors.add(:amount, :not_a_number)
    elsif CorrecaoDeTurno.change_receipt(@other_receipt, attributes.merge(amount: amount),
                                         admin: current_user, reason: params[:reason])
      return redirect_to shift_path_for(@other_receipt.user, @other_receipt.received_at),
        notice: t("correcoes_de_turno.receipt_updated", amount: helpers.number_to_currency(@other_receipt.amount))
    end

    render :edit, status: :unprocessable_content
  end

  def destroy
    if CorrecaoDeTurno.remove_receipt(@other_receipt, admin: current_user, reason: params[:reason])
      redirect_to shift_path_for(@other_receipt.user, @other_receipt.received_at), status: :see_other,
        notice: t("correcoes_de_turno.receipt_removed", amount: helpers.number_to_currency(@other_receipt.amount))
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_other_receipt
      @other_receipt = OutroRecebimento.find(params.expect(:id))
    end
end
