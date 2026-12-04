# Role-based access, shared by the web and the JSON API: a controller names
# the permission each action needs.
#
#   requires_permission "users.manage"
#   requires_permission "announcements.view", only: %i[index show]
#
# An unknown permission raises when the class loads, so an undeclared
# permission can't ship. The grant's scope (self | team | all) lands in
# Current.scope; `scoped(relation, :column)` applies it to a query.
module Authorization
  extend ActiveSupport::Concern

  included do
    helper_method :can? if respond_to?(:helper_method)
  end

  class_methods do
    def requires_permission(key, **options)
      resource, action = key.split(".", 2)
      raise ArgumentError, "unknown permission #{key} (add it to Policy::PERMISSIONS)" unless Policy.known?(resource, action)
      before_action(**options) { authorize!(resource, action) }
    end
  end

  private

  def can?(key) = Current.can?(key)

  # Narrows `relation` to the caller's own rows unless the grant's scope is
  # "all" (`column` holds the owning user id).
  def scoped(relation, column)
    Current.scope&.dig(:kind) == "all" ? relation : relation.where(column => Current.user_id)
  end

  def authorize!(resource, action)
    raise AppError::NotAuthenticated unless Current.user_id
    grant = Current.grants.find { it[:resource] == resource && it[:action] == action }
    raise Role::PermissionNotGranted.new(message: "Permission not granted: #{resource}.#{action}") unless grant

    Current.scope =
      case grant[:scope]
      when "all" then { kind: "all" }
      when "team" then raise Role::TeamScopeUnavailable # no team hierarchy yet
      else { kind: "self", user_id: Current.user_id }
      end
  end
end
