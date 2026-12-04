module Admin
  # Saves the permission matrix of a role: grants[<resource.action>][scope].
  # A missing scope means "not granted".
  class RolePermissionsController < ApplicationController
    requires_permission "roles.manage"

    def update
      role = Role.includes(:role_permissions).find(params[:role_id])
      before = role.role_permissions.map(&:as_json)
      grants = params.fetch(:grants, {}).to_unsafe_h.filter_map do |key, scope|
        resource, action = key.to_s.split(".", 2)
        next if scope.blank?
        raise AppError::Validation unless Policy.known?(resource, action) && %w[self all].include?(scope)
        { resource:, action:, scope: }
      end
      role.replace_permissions!(grants)
      audit "role.permissions.set", "role", role.id, before:, after: grants
      redirect_to admin_role_path(role), notice: t(".saved"), status: :see_other
    end
  end
end
