# Troca da própria senha
class PasswordsController < ApplicationController
  def edit
  end

  def update
    password_params = params.expect(user: [ :password, :password_confirmation ])

    if !current_user.authenticate(params[:current_password].to_s)
      current_user.errors.add(:base, :wrong_current_password)
    elsif password_params[:password].blank?
      current_user.errors.add(:password, :blank)
    elsif current_user.update(password_params)
      return redirect_to root_path, notice: t("passwords.updated")
    end

    render :edit, status: :unprocessable_content
  end
end
