module Api
  # Short-lived HS256 JWT carried as `Authorization: Bearer`.
  # Claims: sub (user id), roleId, sid (session id), iat, exp. The signing
  # key is derived from secret_key_base, so there is no extra secret to set.
  module AccessToken
    module_function

    def issue(user, session_id)
      now = Time.current.to_i
      payload = { sub: user.id, roleId: user.role_id, sid: session_id, iat: now, exp: now + Policy::ACCESS_TOKEN_TTL.to_i }
      JWT.encode(payload, secret, "HS256")
    end

    def expires_in = Policy::ACCESS_TOKEN_TTL.to_i

    # The claims, or nil when the token is invalid or expired.
    def decode(token)
      claims, = JWT.decode(token, secret, true, algorithm: "HS256", required_claims: %w[exp sub])
      claims
    rescue JWT::DecodeError
      nil
    end

    def secret = @secret ||= Rails.application.key_generator.generate_key("api/access-token", 64)
  end
end
