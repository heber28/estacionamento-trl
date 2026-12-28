class SessoesController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_sessao_path, alert: t("sessoes.rate_limited") }

  layout "sessoes"

  def new
  end

  def create
    if user = Usuario.authenticate_active(username: params[:username].to_s, password: params[:password].to_s)
      start_new_session_for user
      redirect_to after_authentication_url
    else
      redirect_to new_sessao_path(username: params[:username]), alert: t("sessoes.invalid")
    end
  end

  def destroy
    terminate_session
    redirect_to new_sessao_path, notice: t("sessoes.signed_out"), status: :see_other
  end
end
