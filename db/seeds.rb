# Syncs the permission catalog from Policy, the Super Admin system role with
# every permission, and the Super Admin user (SUPER_ADMIN_EMAIL /
# SUPER_ADMIN_PASSWORD). Idempotent: re-running keeps choices made in the UI
# (e.g. required 2FA on the role). Without the two variables the catalog and
# role are still synced (a first deploy runs this from db:prepare); set them
# and run `bin/rails db:seed` to create the admin.
app = Rails.configuration.app
admin = app.super_admin_email.present? && app.super_admin_password.present?

ActiveRecord::Base.transaction do
  Policy::PERMISSIONS.each { Permission.find_or_create_by!(it) }
  Permission.where.not(id: Policy::PERMISSIONS.map { Permission.find_by!(it).id }).delete_all

  # 2FA starts off so a fresh install can sign in; an admin turns it on per role.
  role = Role.find_or_initialize_by(id: Role::SUPER_ADMIN_ID)
  role.update!(name: role.name || "Super Admin", description: role.description || "Full system access", is_system: true)
  Policy::PERMISSIONS.each do |permission|
    role.role_permissions.find_or_initialize_by(permission).update!(scope: "all")
  end
  Role.invalidate_grants(role.id)

  if admin
    user = User.find_or_initialize_by(email: app.super_admin_email)
    if user.new_record?
      user.assign_attributes(full_name: "Super Admin", password: app.super_admin_password, email_verified_at: Time.current)
    end
    user.update!(role:, is_active: true)
  end
end

puts "seed done: #{Policy::PERMISSIONS.size} permissions, " +
     (admin ? "super admin #{app.super_admin_email}" : "no super admin (set SUPER_ADMIN_EMAIL and SUPER_ADMIN_PASSWORD, then run db:seed)")
