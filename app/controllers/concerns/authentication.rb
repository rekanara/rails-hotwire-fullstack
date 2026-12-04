# Web sign-in, after the Rails 8 authentication generator: a signed,
# HttpOnly `session_id` cookie points at a Session row. Revoking the row (sign
# out elsewhere, password change, deactivation) ends the browser session on
# its next request. Every action requires a session unless the controller
# opts out with `allow_unauthenticated_access`.
module Authentication
  extend ActiveSupport::Concern

  COOKIE = :session_id

  included do
    before_action :require_authentication
    helper_method :authenticated?, :current_user
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private

  def authenticated? = resume_session.present?
  def current_user = Current.user

  def require_authentication
    resume_session || request_authentication
  end

  def resume_session
    Current.session ||= Session.resume(cookies.signed[COOKIE])&.tap { it.touch_seen!(ip: request.remote_ip) }
  end

  def request_authentication
    session[:return_to_after_authenticating] = request.url if request.get? && !turbo_frame_request?
    redirect_to new_session_path, alert: (t("auth.sign_in_required") unless request.path == root_path)
  end

  def after_authentication_url = session.delete(:return_to_after_authenticating) || root_url

  # Fresh Rails session (no fixation), then the signed cookie.
  def start_new_session_for(user_session)
    return_to = session[:return_to_after_authenticating]
    reset_session
    session[:return_to_after_authenticating] = return_to if return_to
    Current.session = user_session
    I18n.locale = user_session.user.locale # the flash after sign-in speaks their language
    cookies.signed[COOKIE] = { value: user_session.id, expires: Policy::WEB_SESSION_TTL.from_now, httponly: true, same_site: :lax }
  end

  def terminate_session
    Current.session&.revoke!
    cookies.delete(COOKIE)
    reset_session
  end
end
