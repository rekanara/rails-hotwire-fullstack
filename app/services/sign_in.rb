# Password sign-in and the two-factor challenge that may follow it, shared
# by the web (session cookie) and the JSON API (tokens). Each step returns a
# Result: either a started Session or a 2FA challenge.
class SignIn
  InvalidCredentials = User::WrongPassword

  # challenge: { token:, setup_required: } plus, when setup is required, the
  # enrolment (`two_factor`) so the caller can show the QR code / secret.
  Result = Data.define(:user, :session, :challenge, :backup_codes) do
    def challenge? = challenge.present?
  end

  def initialize(user_agent:, ip:)
    @user_agent = user_agent
    @ip = ip
  end

  def with_password(email, password)
    user = User.includes(:role, :two_factor).find_by(email: email.to_s.strip.downcase)
    unless user&.can_authenticate?
      User.burn_password(password) # same cost as a real miss
      raise InvalidCredentials
    end
    raise InvalidCredentials unless user.password_matches?(password)

    two_factor = user.two_factor
    return challenge(user, two_factor) if user.role.require_two_factor || two_factor&.enabled?

    start(user)
  end

  # Completes a challenge with a TOTP code. First-time setup enables 2FA and
  # returns the backup codes once.
  def with_totp(challenge_token, code)
    token = UserToken.find_link(UserToken::TWO_FACTOR, challenge_token) or raise TwoFactor::InvalidCode
    two_factor = token.user.two_factor
    unless two_factor&.verify(code)
      token.miss!
      raise TwoFactor::InvalidCode
    end

    first_time = !two_factor.enabled?
    codes = ApplicationRecord.transaction do
      raise TwoFactor::InvalidCode unless token.use!
      two_factor.enable!
      BackupCode.regenerate!(token.user) if first_time
    end
    start(token.user, backup_codes: codes)
  end

  # Completes a challenge with a single-use backup code.
  def with_backup_code(challenge_token, code)
    token = UserToken.find_link(UserToken::TWO_FACTOR, challenge_token) or raise TwoFactor::InvalidCode
    raise TwoFactor::InvalidCode unless token.user.two_factor&.enabled?

    # false: wrong code (counts as a miss); nil: the challenge was used meanwhile.
    redeemed = ApplicationRecord.transaction do
      BackupCode.redeem(token.user, code) && (token.use! || raise(ActiveRecord::Rollback))
    end
    token.miss! if redeemed == false
    raise TwoFactor::InvalidCode unless redeemed
    start(token.user)
  end

  # The enrolment of a pending setup challenge (to redraw its QR code).
  def self.pending_setup(challenge_token)
    token = UserToken.find_link(UserToken::TWO_FACTOR, challenge_token) or return
    two_factor = token.user.two_factor
    two_factor unless two_factor&.enabled?
  end

  private

  def start(user, backup_codes: nil)
    user.reload
    raise InvalidCredentials unless user.can_authenticate?

    session = Session.start!(user, user_agent: @user_agent, ip: @ip)
    Current.set(user_id: user.id) { AuditLog.record("auth.sign_in", "user", user.id, after: { sessionId: session.id, ip: @ip }) }
    Result.new(user:, session:, challenge: nil, backup_codes:)
  end

  # A role that requires 2FA, with nothing enrolled yet, gets the setup
  # enrolment along with the challenge.
  def challenge(user, two_factor)
    setup_required = !two_factor&.enabled?
    two_factor = TwoFactor.enroll!(user) if setup_required
    token = UserToken.issue_link!(user, UserToken::TWO_FACTOR, Policy::TWO_FACTOR_CHALLENGE_TTL)
    payload = { token:, setup_required:, two_factor: (two_factor if setup_required) }
    Result.new(user:, session: nil, challenge: payload, backup_codes: nil)
  end
end
