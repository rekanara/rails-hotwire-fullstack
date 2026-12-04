# Forgot / reset password by emailed link. The request answers the same for
# every address, so it can't be used to probe for accounts.
class PasswordsController < ApplicationController
  include LoginThrottle

  allow_unauthenticated_access
  throttle_logins only: %i[create update]
  before_action :set_token, only: %i[edit update]
  layout "auth"

  def new; end

  def create
    PasswordReset.request(params[:email])
    redirect_to new_session_path, notice: t(".sent")
  end

  def edit; end

  def update
    user = PasswordReset.reset(channel: UserToken::WEB, token: params[:token],
                               new_password: params[:password], confirmation: params[:password_confirmation])
    return redirect_to(new_password_path, alert: t("errors.codes.INVALID_TOKEN")) unless user
    redirect_to new_session_path, notice: t(".updated")
  rescue ActiveRecord::RecordInvalid => e
    @errors = e.record.errors
    render :edit, status: :unprocessable_content
  end

  private

  def set_token
    redirect_to new_password_path, alert: t("errors.codes.INVALID_TOKEN") unless PasswordReset.find(params[:token])
  end
end
