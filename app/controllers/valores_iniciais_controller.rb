# Dinheiro a depositar que veio do sistema anterior. Só para administradores;
# depois de depositado, o valor não pode mais ser excluído.
class ValoresIniciaisController < ApplicationController
  include MoneyParams

  before_action :require_admin

  def new
    @initial_amount = ValorInicial.new(dated_on: Date.current)
  end

  def create
    values = params.expect(valor_inicial: [ :amount, :dated_on, :description ])
    @initial_amount = ValorInicial.new(user: current_user, dated_on: values[:dated_on], description: values[:description])
    amount = parse_money(values[:amount])

    if amount == :invalid
      @initial_amount.errors.add(:amount, :not_a_number)
    elsif amount.nil?
      @initial_amount.errors.add(:amount, :blank)
    else
      @initial_amount.amount = amount
      if @initial_amount.save
        return redirect_to depositos_bancarios_path,
          notice: t("valores_iniciais.created", amount: helpers.number_to_currency(amount))
      end
    end

    render :new, status: :unprocessable_content
  end

  def destroy
    initial_amount = ValorInicial.to_deposit.find_by(id: params.expect(:id))
    if initial_amount
      initial_amount.destroy!
      redirect_to depositos_bancarios_path, status: :see_other,
        notice: t("valores_iniciais.destroyed", amount: helpers.number_to_currency(initial_amount.amount))
    else
      redirect_to depositos_bancarios_path, status: :see_other, alert: t("valores_iniciais.not_pending")
    end
  end
end
