# The caller of the current request or job. The web sets `session` (and the
# user through it); the JSON API sets the ids from the access token.
class Current < ActiveSupport::CurrentAttributes
  attribute :session, :user_id, :role_id, :session_id, :ip_address, :user_agent
  attribute :scope # resolved by `requires_permission`: { kind: "all" | "self", user_id: }
  attribute :settings

  def session=(session)
    super
    self.user_id = session&.user_id
    self.role_id = session&.user&.role_id
    self.session_id = session&.id
  end

  def user = session&.user

  # The role's grants, [{ resource:, action:, scope: }] (cached, see Role.grants_for).
  def grants = role_id ? Role.grants_for(role_id) : []
  def can?(key) = grants.any? { "#{it[:resource]}.#{it[:action]}" == key }
end
