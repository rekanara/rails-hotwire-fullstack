module Api
  # A mobile/SPA sign-in is a Session plus a family of rotating refresh
  # tokens. Replaying a used token revokes the whole session.
  class RefreshToken < ApplicationRecord
    self.table_name = "refresh_tokens"

    InvalidRefresh = AppError.define(:unauthorized, "INVALID_REFRESH_TOKEN", "Refresh token is invalid or expired")
    ReuseDetected = AppError.define(:unauthorized, "REFRESH_TOKEN_REUSE_DETECTED", "Refresh token reuse detected; session revoked")

    belongs_to :session

    # A first token for a freshly started session; returns the raw token.
    def self.issue!(session)
      raw = Secrets.token(48)
      create!(session:, token_digest: Secrets.digest(raw), expires_at: Policy::REFRESH_TOKEN_TTL.from_now)
      raw
    end

    # Rotates a token in one transaction and returns [session, raw]. A
    # replayed token revokes the family; the revocation commits before the
    # error is raised.
    def self.rotate!(raw)
      failure = nil
      result = transaction do
        token = includes(session: :user).find_by(token_digest: Secrets.digest(raw))
        raise InvalidRefresh unless token

        session = token.session
        if token.used_at
          session.revoke!
          failure = ReuseDetected
          next
        end
        raise InvalidRefresh if token.expires_at.past? || session.revoked_at
        unless session.user.can_authenticate?
          session.revoke!
          failure = InvalidRefresh
          next
        end

        next_raw = Secrets.token(48)
        # Compare-and-set: of two concurrent refreshes with one token, one wins.
        claimed = where(id: token.id, used_at: nil).update_all(used_at: Time.current, replaced_by_digest: Secrets.digest(next_raw))
        if claimed.zero?
          session.revoke!
          failure = ReuseDetected
          next
        end
        create!(session:, token_digest: Secrets.digest(next_raw), expires_at: Policy::REFRESH_TOKEN_TTL.from_now)
        session.update_columns(last_seen_at: Time.current) # keeps a used session out of the cleanup
        [ session, next_raw ]
      end
      raise failure if failure
      result
    end

    # Revokes the token's session. Unknown tokens are ignored (idempotent).
    def self.revoke!(raw) = find_by(token_digest: Secrets.digest(raw))&.session&.revoke!

    # Spent or expired tokens older than the cutoff (registered with Maintenance).
    def self.purge(cutoff) = where(used_at: ...cutoff).or(where(expires_at: ...cutoff)).delete_all
  end
end
