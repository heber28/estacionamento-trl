class ApplicationController < ActionController::Base
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :current_user

  private
    def current_user
      Current.user
    end

    # Tela do turno que contém o horário: o fechamento ou o turno em aberto
    def shift_path_for(operator, time)
      closing = FechamentoDeTurno.covering(operator, time)
      closing ? fechamento_de_turno_path(closing) : new_fechamento_de_turno_path(user_id: operator.id)
    end

    def require_admin
      redirect_to root_path, alert: t("authorization.admin_only") unless current_user&.admin?
    end
end
