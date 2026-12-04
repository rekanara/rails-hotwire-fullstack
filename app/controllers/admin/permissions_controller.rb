module Admin
  # The permission catalog (Policy::PERMISSIONS) and which roles hold each.
  class PermissionsController < ApplicationController
    requires_permission "permissions.view"

    def index
      @holders = RolePermission.includes(:role).group_by(&:key)
    end
  end
end
