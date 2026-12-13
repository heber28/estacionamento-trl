class ProductsController < ApplicationController
  before_action :require_admin
  before_action :set_product, only: %i[ edit update ]

  def index
    @products = Product.ordered
  end

  def new
    @product = Product.new
  end

  def create
    @product = Product.new(product_params)

    if @product.save
      redirect_to products_path, notice: t("products.created", name: @product.name)
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @product.update(product_params)
      redirect_to products_path, notice: t("products.updated", name: @product.name), status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_product
      @product = Product.find(params.expect(:id))
    end

    def product_params
      params.expect(product: [ :name, :price, :active ])
    end
end
