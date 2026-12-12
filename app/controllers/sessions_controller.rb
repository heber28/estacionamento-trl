class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_session_path, alert: t("sessions.rate_limited") }

  layout "sessions"

  def new
  end

  def create
    if user = User.authenticate_active(username: params[:username].to_s, password: params[:password].to_s)
      start_new_session_for user
      redirect_to after_authentication_url
    else
      redirect_to new_session_path(username: params[:username]), alert: t("sessions.invalid")
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, notice: t("sessions.signed_out"), status: :see_other
  end
end
