# Taxa e prazo de crédito do cartão e do Pix, usados na saída. O :id da rota é
# a forma de pagamento (debit, credit ou pix).
class TaxasDeCartaoController < ApplicationController
  include MoneyParams

  before_action :require_admin
  before_action :load_card_fees

  def index
  end

  def update
    card_fee = @card_fees.find { |fee| fee.payment_method == params[:id] } || raise(ActiveRecord::RecordNotFound)
    values = params.expect(taxa_de_cartao: [ :percentage, :days_to_credit ])
    percentage = parse_money(values[:percentage].to_s.delete("%"), decimals: 4)
    card_fee.days_to_credit = values[:days_to_credit]
    card_fee.percentage = percentage == :invalid ? values[:percentage] : percentage

    if percentage == :invalid
      card_fee.errors.add(:percentage, :not_a_number)
    elsif card_fee.save
      return redirect_to taxas_de_cartao_path, status: :see_other,
        notice: t("taxas_de_cartao.updated", method: card_fee.human_payment_method)
    end
    render :index, status: :unprocessable_content
  end

  private
    def load_card_fees
      @card_fees = TaxaDeCartao::METHODS.map { |method| TaxaDeCartao.find_or_initialize_by(payment_method: method) }
    end
end
