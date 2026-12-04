# Sign in with email + password; a role or user with 2FA continues at the
# challenge (TwoFactorChallengesController).
class SessionsController < ApplicationController
  include LoginThrottle

  allow_unauthenticated_access only: %i[new create]
  throttle_logins only: :create
  layout "auth"

  def new
    redirect_to root_path if authenticated?
  end

  def create
    result = SignIn.new(user_agent: request.user_agent, ip: request.remote_ip).with_password(params[:email], params[:password])
    if result.challenge?
      session[:two_factor_challenge] = result.challenge[:token]
      redirect_to two_factor_challenge_path
    else
      start_new_session_for result.session
      redirect_to after_authentication_url, notice: t(".signed_in")
    end
  rescue SignIn::InvalidCredentials => e
    @email = params[:email]
    flash.now[:alert] = e.translated
    render :new, status: :unprocessable_content
  end

  def destroy
    AuditLog.record("auth.sign_out", "session", Current.session_id)
    terminate_session
    redirect_to new_session_path, notice: t(".signed_out"), status: :see_other
  end
end
