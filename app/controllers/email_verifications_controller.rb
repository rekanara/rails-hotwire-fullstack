# The emailed link opens a confirm page (a GET never consumes the token, so
# mail scanners prefetching links can't burn it); the button confirms.
class EmailVerificationsController < ApplicationController
  include LoginThrottle

  allow_unauthenticated_access only: %i[show update]
  throttle_logins only: %i[update create] # create mails a link
  layout "auth", only: :show

  def show
    redirect_to new_session_path, alert: t("errors.codes.INVALID_TOKEN") unless UserToken.find_link(UserToken::EMAIL_VERIFY, params[:token])
  end

  def update
    User.verify_email!(params[:token])
    redirect_to (authenticated? ? account_profile_path : new_session_path), notice: t(".verified")
  rescue UserToken::InvalidToken => e
    redirect_to new_session_path, alert: e.translated
  end

  # Signed in: mails a fresh link.
  def create
    current_user.send_email_verification!
    redirect_to account_profile_path, notice: t(".sent")
  end
end
