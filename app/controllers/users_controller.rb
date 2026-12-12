class UsersController < ApplicationController
  before_action :require_admin
  before_action :set_user, only: %i[ edit update ]

  def index
    @users = User.ordered
  end

  def new
    @user = User.new(role: "operator")
  end

  def create
    @user = User.new(user_params)

    if @user.save
      redirect_to users_path, notice: t("users.created", name: @user.name)
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if self_lockout?
      @user.assign_attributes(user_params)
      @user.errors.add(:base, :self_lockout)
      return render :edit, status: :unprocessable_content
    end

    if @user.update(user_params)
      redirect_to users_path, notice: t("users.updated", name: @user.name), status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_user
      @user = User.find(params.expect(:id))
    end

    def user_params
      permitted = params.expect(user: [ :name, :username, :role, :active, :password, :password_confirmation ])
      # Na edição, senha em branco mantém a atual
      permitted.except(:password, :password_confirmation).tap do |attrs|
        if permitted[:password].present? || @user.nil? || @user.new_record?
          attrs[:password] = permitted[:password]
          attrs[:password_confirmation] = permitted[:password_confirmation]
        end
      end
    end

    # O admin não pode se desativar nem tirar o próprio perfil de administrador
    def self_lockout?
      return false unless @user == current_user

      attrs = params.fetch(:user, {})
      (attrs.key?(:active) && !ActiveModel::Type::Boolean.new.cast(attrs[:active])) ||
        (attrs.key?(:role) && attrs[:role] != "admin")
    end
end
