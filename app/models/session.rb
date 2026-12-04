# One sign-in. A browser holds its id in a signed cookie (see the
# Authentication concern); a mobile app holds a family of rotating refresh
# tokens (see Api::RefreshToken). Revoking the row signs either out.
class Session < ApplicationRecord
  NotFound = AppError.define(:not_found, "SESSION_NOT_FOUND", "Session not found")
  TOUCH_EVERY = 5.minutes

  belongs_to :user

  scope :active, -> { where(revoked_at: nil) }
  scope :newest_first, -> { order(Arel.sql("COALESCE(sessions.last_seen_at, sessions.created_at) DESC"), id: :desc) }

  def self.start!(user, user_agent:, ip:)
    transaction do
      user.update_column(:last_login_at, Time.current)
      create!(user:, user_agent: user_agent.to_s.first(512).presence, ip_address: ip.presence, last_seen_at: Time.current)
    end
  end

  # A web session that is still usable: not revoked, inside its lifetime and
  # its user may still sign in.
  def self.resume(id)
    session = active.includes(user: :role).find_by(id:, created_at: Policy::WEB_SESSION_TTL.ago..) if id
    session if session&.user&.can_authenticate?
  end

  def revoke! = self.class.where(id:, revoked_at: nil).update_all(revoked_at: Time.current)

  # Records activity, at most once per TOUCH_EVERY to spare writes.
  def touch_seen!(ip:)
    return if last_seen_at&.after?(TOUCH_EVERY.ago)
    update_columns(last_seen_at: Time.current, ip_address: ip.presence || ip_address)
  end

  def last_used_at = last_seen_at || created_at

  # "Chrome on macOS" style label from the user agent.
  def device_label
    ua = user_agent.to_s
    browser = ua[/Edg|OPR|Firefox|Chrome|Safari/]&.then { { "Edg" => "Edge", "OPR" => "Opera" }.fetch(it, it) }
    os = ua[/Windows|Mac OS X|Android|iPhone|iPad|Linux/]&.then { { "Mac OS X" => "macOS", "iPhone" => "iOS", "iPad" => "iPadOS" }.fetch(it, it) }
    [ browser, os ].compact.join(" · ").presence || ua.first(60).presence
  end
end
