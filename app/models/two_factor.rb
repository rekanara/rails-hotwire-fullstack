# TOTP enrolment. The secret is encrypted at rest (Active Record Encryption,
# keys derived from secret_key_base). Enabled once a code is confirmed.
class TwoFactor < ApplicationRecord
  InvalidCode = AppError.define(:unauthorized, "INVALID_TWO_FACTOR_CODE", "Invalid two-factor code")
  AlreadyEnabled = AppError.define(:conflict, "TWO_FACTOR_ALREADY_ENABLED", "Two-factor authentication is already enabled")
  NotEnabled = AppError.define(:conflict, "TWO_FACTOR_NOT_ENABLED", "Two-factor authentication is not enabled")
  Required = AppError.define(:forbidden, "TWO_FACTOR_REQUIRED", "Your role requires two-factor authentication")

  belongs_to :user
  encrypts :secret

  # Starts (or restarts) enrolment with a fresh secret; disabled until confirmed.
  def self.enroll!(user)
    record = find_or_initialize_by(user:)
    record.update!(secret: ROTP::Base32.random, enabled_at: nil, last_used_step: nil)
    record
  end

  def enabled? = enabled_at.present?
  def enable! = update!(enabled_at: enabled_at || Time.current)
  def provisioning_uri = totp.provisioning_uri(user.email)

  # The otpauth:// URI as an inline SVG QR code for authenticator apps.
  def qr_svg = RQRCode::QRCode.new(provisioning_uri).as_svg(module_size: 4, standalone: true, use_path: true, viewbox: true)

  # Accepts the previous, current and next 30-second step, each step once:
  # a code that already got someone in can't be replayed.
  def verify(code)
    return false unless code.to_s.match?(/\A\d{6}\z/)
    at = totp.verify(code.to_s, drift_behind: 30, drift_ahead: 30, after: last_used_step&.*(totp.interval))
    return false unless at
    step = at / totp.interval
    # Compare-and-set, so two concurrent requests can't both use the step.
    self.class.where(id:).where("last_used_step IS NULL OR last_used_step < ?", step).update_all(last_used_step: step) == 1
  end

  private

  def totp = ROTP::TOTP.new(secret, issuer: AppSetting.current.app_name)
end
