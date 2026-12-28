class UsuariosController < ApplicationController
  before_action :require_admin
  before_action :set_user, only: %i[ edit update ]

  def index
    @users = Usuario.ordered
  end

  def new
    @user = Usuario.new(role: "operator")
  end

  def create
    @user = Usuario.new(user_params)

    if @user.save
      redirect_to usuarios_path, notice: t("usuarios.created", name: @user.name)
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
      redirect_to usuarios_path, notice: t("usuarios.updated", name: @user.name), status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  private
    def set_user
      @user = Usuario.find(params.expect(:id))
    end

    def user_params
      permitted = params.expect(usuario: [ :name, :username, :role, :active, :password, :password_confirmation ])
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

      attrs = params.fetch(:usuario, {})
      (attrs.key?(:active) && !ActiveModel::Type::Boolean.new.cast(attrs[:active])) ||
        (attrs.key?(:role) && attrs[:role] != "admin")
    end
end
