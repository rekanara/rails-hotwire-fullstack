module Admin
  # Roles and their grants. System roles keep their name and grants.
  class RolesController < ApplicationController
    requires_permission "roles.manage"
    before_action :set_role, only: %i[show edit update destroy]

    def index
      roles = Role.all
      roles = roles.search(params[:q].to_s.strip.first(100)) if params[:q].present?
      @roles = roles.with_user_count.order(:is_system, :name)
    end

    # The permission matrix.
    def show; end

    def new
      @role = Role.new
    end

    def create
      @role = Role.new(role_params)
      return render(:new, status: :unprocessable_content) unless @role.valid?
      @role.save_unique!
      audit "role.create", "role", @role.id, after: @role.slice(:name, :description, :require_two_factor)
      saved admin_role_path(@role), t(".created")
    rescue Role::NameTaken => e
      @role.errors.add(:name, e.translated)
      render :new, status: :unprocessable_content
    end

    def edit; end

    def update
      before = @role.slice(:name, :description, :require_two_factor)
      @role.assign_attributes(role_params)
      return render(:edit, status: :unprocessable_content) unless @role.valid?
      @role.save_unique!
      audit "role.update", "role", @role.id, before:, after: @role.slice(:name, :description, :require_two_factor)
      saved admin_role_path(@role), t(".updated")
    rescue Role::NameTaken => e
      @role.errors.add(:name, e.translated)
      render :edit, status: :unprocessable_content
    end

    def destroy
      @role.ensure_deletable!
      @role.destroy!
      Role.invalidate_grants(@role.id)
      audit "role.delete", "role", @role.id, before: @role.slice(:name)
      redirect_to admin_roles_path, notice: t(".deleted"), status: :see_other
    end

    private

    def set_role
      @role = Role.with_user_count.includes(:role_permissions).find(params[:id])
    end

    def role_params = params.expect(role: %i[name description require_two_factor])
  end
end
