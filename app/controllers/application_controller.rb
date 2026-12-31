class ApplicationController < ActionController::Base
  before_action :close_forgotten_shifts # antes do login: pode encerrar a sessão
  include Authentication
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :current_user

  private
    # Sem depender de um processo em segundo plano: confere no máximo uma vez
    # por minuto, quando alguém usa o sistema
    def close_forgotten_shifts
      Rails.cache.fetch("fechamento_de_turno/close_forgotten", expires_in: 1.minute) do
        FechamentoDeTurno.close_forgotten
        true
      end
    end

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
