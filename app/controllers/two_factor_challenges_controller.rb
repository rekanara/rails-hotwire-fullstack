# Second sign-in step: a TOTP code or a backup code. When the role requires
# 2FA and none is set up yet, the page shows the QR code to enrol first; the
# backup codes are then shown once on the 2FA page.
class TwoFactorChallengesController < ApplicationController
  include LoginThrottle

  allow_unauthenticated_access
  throttle_logins only: :create
  before_action :require_challenge
  layout "auth"

  def show
    @setup = SignIn.pending_setup(challenge)
  end

  def create
    sign_in = SignIn.new(user_agent: request.user_agent, ip: request.remote_ip)
    result = params[:backup_code].present? ? sign_in.with_backup_code(challenge, params[:backup_code]) : sign_in.with_totp(challenge, params[:code])
    start_new_session_for result.session
    if result.backup_codes
      flash[:backup_codes] = result.backup_codes
      redirect_to account_two_factor_path, notice: t(".enabled")
    else
      redirect_to after_authentication_url, notice: t("sessions.create.signed_in")
    end
  rescue TwoFactor::InvalidCode => e
    @setup = SignIn.pending_setup(challenge)
    flash.now[:alert] = e.translated
    render :show, status: :unprocessable_content
  end

  private

  def challenge = session[:two_factor_challenge]

  def require_challenge
    redirect_to new_session_path, alert: t("two_factor_challenges.expired") if challenge.blank?
  end
end
