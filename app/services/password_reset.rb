# Forgot / reset password, by web link or by a 6-digit code (mobile apps).
module PasswordReset
  module_function

  # Mails a link (web) or a code (mobile). Unknown emails are silently
  # ignored, and the mail goes out from a job, so neither the answer nor its
  # latency tells registered emails apart.
  def request(email, channel: UserToken::WEB)
    user = User.find_by(email: email.to_s.strip.downcase)
    return unless user&.can_authenticate?

    if channel == UserToken::MOBILE
      code = UserToken.issue_code!(user, UserToken::PASSWORD_RESET, Policy::PASSWORD_RESET_CODE_TTL)
      AuthMailer.with(user:, code:).password_reset_code.deliver_later
    else
      token = UserToken.issue_link!(user, UserToken::PASSWORD_RESET, Policy::PASSWORD_RESET_LINK_TTL)
      AuthMailer.with(user:, token:).password_reset_link.deliver_later
    end
  end

  # The usable link token, or nil.
  def find(token) = UserToken.find_link(UserToken::PASSWORD_RESET, token)

  # Applies the new password and signs out every session. Returns the user,
  # or nil for an invalid token/code (no account probing). Raises
  # ActiveRecord::RecordInvalid for a password the model refuses.
  def reset(channel:, new_password:, confirmation: nil, token: nil, email: nil, otp: nil)
    record =
      if channel == UserToken::WEB
        find(token)
      elsif (user = User.find_by(email: email.to_s.strip.downcase))
        UserToken.match_code(user, UserToken::PASSWORD_RESET, otp)
      end
    return unless record

    ApplicationRecord.transaction do
      next unless record.use!
      record.user.change_password!(new_password, confirmation:)
      AuditLog.record("auth.password_reset", "user", record.user.id)
      record.user
    end
  end
end
