module Api
  module V1
    # Sign-in, refresh rotation, sign-out and the current user. Web clients
    # get the refresh token as an HttpOnly cookie scoped to /api/v1/auth;
    # native apps send `X-Client: mobile` and get it in the JSON body instead.
    class AuthController < Api::BaseController
      REFRESH_COOKIE = :refresh_token
      COOKIE_OPTIONS = { path: "/api/v1/auth", httponly: true, secure: true, same_site: :strict }.freeze

      MissingRefresh = AppError.define(:unauthorized, "MISSING_REFRESH_TOKEN", "No refresh token cookie present")

      allow_unauthenticated_access except: :me
      # Credentials are throttled apart from the global limit, so loosening
      # THROTTLE_LIMIT never loosens login. Refresh runs in every open tab,
      # so it gets its own, looser bucket.
      throttle :login, to: Rails.configuration.app.login_throttle_limit, only: %i[login verify_two_factor verify_backup_code]
      throttle :refresh, to: Rails.configuration.app.login_throttle_limit * 6, only: %i[refresh logout]

      def login
        input = validated(email: { required: true, email: true }, password: password_rule)
        deliver sign_in.with_password(input[:email], input[:password])
      end

      def verify_two_factor
        input = validated(challengeToken: { required: true, length: 32..256 }, code: { required: true, format: Api::ParamValidation::SIX_DIGITS })
        deliver sign_in.with_totp(input[:challengeToken], input[:code])
      end

      def verify_backup_code
        input = validated(challengeToken: { required: true, length: 32..256 }, backupCode: { required: true, length: 1..32 })
        deliver sign_in.with_backup_code(input[:challengeToken], input[:backupCode])
      end

      def refresh
        token = incoming_refresh_token
        if token.blank?
          clear_refresh_cookie
          raise MissingRefresh
        end

        session, raw = RefreshToken.rotate!(token)
        body = { accessToken: AccessToken.issue(session.user, session.id), accessTokenExpiresInSeconds: AccessToken.expires_in }
        hand_out_refresh_token(raw, body)
        render_ok body
      rescue RefreshToken::InvalidRefresh, RefreshToken::ReuseDetected
        clear_refresh_cookie
        raise
      end

      # Idempotent: unknown tokens are ignored.
      def logout
        token = incoming_refresh_token
        RefreshToken.revoke!(token) if token.present?
        clear_refresh_cookie
        head :no_content
      end

      def me
        user = User.includes(:role).find_by(id: Current.user_id)
        raise SessionUserGone unless user&.can_authenticate?

        render_ok(
          id: user.id, email: user.email, fullName: user.full_name, avatarUrl: Json.blob_url(user.avatar),
          roleId: user.role_id, roleName: user.role.name, emailVerified: user.email_verified_at.present?,
          permissions: Role.grants_for(user.role_id)
        )
      end

      private

      def sign_in = SignIn.new(user_agent: request.user_agent, ip: client_ip)
      # { challengeToken:, setupRequired:, manualKey?, otpauthUrl? } as the contract names them.
      def challenge_json(challenge)
        two_factor = challenge[:two_factor]
        { challengeToken: challenge[:token], setupRequired: challenge[:setup_required],
          **(two_factor ? { manualKey: two_factor.secret, otpauthUrl: two_factor.provisioning_uri } : {}) }
      end

      def mobile? = request.headers["X-Client"].to_s.casecmp?("mobile")

      def deliver(result)
        return render_created({ requiresTwoFactor: true, **challenge_json(result.challenge) }) if result.challenge?

        user = result.user
        body = {
          requiresTwoFactor: false, accessToken: AccessToken.issue(user, result.session.id), accessTokenExpiresInSeconds: AccessToken.expires_in,
          user: { id: user.id, email: user.email, roleId: user.role_id }
        }
        body[:backupCodes] = result.backup_codes if result.backup_codes.present?
        hand_out_refresh_token(RefreshToken.issue!(result.session), body)
        render_created body
      end

      def hand_out_refresh_token(raw, body)
        if mobile?
          body[:refreshToken] = raw
        else
          cookies[REFRESH_COOKIE] = { value: raw, expires: Policy::REFRESH_TOKEN_TTL.from_now, **COOKIE_OPTIONS }
        end
      end

      def clear_refresh_cookie = cookies.delete(REFRESH_COOKIE, **COOKIE_OPTIONS)

      def incoming_refresh_token
        return cookies[REFRESH_COOKIE] unless mobile?
        request.request_parameters["refreshToken"].presence
      rescue ActionDispatch::Http::Parameters::ParseError
        nil
      end
    end
  end
end
