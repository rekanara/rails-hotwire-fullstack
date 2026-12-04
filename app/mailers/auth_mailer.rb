# Account mails. Called with `params` user: plus token: or code:.
class AuthMailer < ApplicationMailer
  def password_reset_code
    branded_mail to: user.email, code: params[:code], expires: localized(Policy::PASSWORD_RESET_CODE_TTL)
  end

  def password_reset_link
    branded_mail to: user.email, url: edit_password_url(params[:token]), expires: localized(Policy::PASSWORD_RESET_LINK_TTL)
  end

  def invite
    branded_mail to: user.email, url: invitation_url(params[:token]), expires: localized(Policy::INVITE_TTL)
  end

  def verify_email
    branded_mail to: user.email, url: email_verification_url(params[:token]), expires: localized(Policy::EMAIL_VERIFICATION_TTL)
  end

  private

  def user = params[:user]
end
