# Venda avulsa de produtos no balcão.
class SalesController < ApplicationController
  include MoneyParams

  before_action :require_admin, only: :destroy

  def new
    @sale = Sale.new
    load_form
  end

  def create
    # Valor entregue só vale para dinheiro
    tendered = parse_money(params[:tendered]) if params[:payment_method] == "cash"
    @sale = Sale.build_from(quantities_param, user: current_user, payment_method: params[:payment_method],
                                              tendered: (tendered unless tendered == :invalid))

    if tendered == :invalid
      @sale.errors.add(:base, :invalid_tendered)
    elsif @sale.save
      return redirect_to new_sale_path, notice: created_notice
    end

    load_form
    render :new, status: :unprocessable_content
  end

  # Cancela uma venda registrada por engano
  def destroy
    sale = Sale.find(params.expect(:id))
    history = history_tickets_path(date: sale.sold_at.to_date)

    if ShiftClosing.covers?(sale.user, sale.sold_at)
      redirect_to history, status: :see_other, alert: t("shift_closings.receipt_closed", name: sale.user.name)
    else
      sale.destroy!
      redirect_to history, status: :see_other, notice: t("sales.destroyed", total: helpers.number_to_currency(sale.total))
    end
  end

  private
    def quantities_param
      params.fetch(:quantities, {}).permit(*Product.active.ids.map(&:to_s)).to_h
    end

    def load_form
      @products = Product.active.ordered
      @recent_sales = current_user.sales.sold_on(Date.current).includes(items: :product).order(sold_at: :desc).limit(5)
    end

    def created_notice
      total = helpers.number_to_currency(@sale.total)
      if @sale.change_due
        t("sales.created_with_change", total: total, change: helpers.number_to_currency(@sale.change_due))
      else
        t("sales.created", total: total)
      end
    end
end
