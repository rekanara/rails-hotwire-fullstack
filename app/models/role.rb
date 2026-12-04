class Role < ApplicationRecord
  # Fixed so seeding is idempotent across environments (same id as the Go API).
  SUPER_ADMIN_ID = "019a0000-0000-7000-8000-000000000001"

  NotFound = AppError.define(:not_found, "ROLE_NOT_FOUND", "Role not found")
  NameTaken = AppError.define(:conflict, "ROLE_NAME_TAKEN", "Role name already exists")
  SystemImmutable = AppError.define(:forbidden, "SYSTEM_ROLE_IMMUTABLE", "System roles cannot be renamed, deleted or have permissions changed")
  InUse = AppError.define(:conflict, "ROLE_IN_USE", "Role still has users assigned")
  LastHolder = AppError.define(:conflict, "LAST_PERMISSION_HOLDER", "No role would be left holding the permission")
  PermissionNotGranted = AppError.define(:forbidden, "PERMISSION_NOT_GRANTED", "Permission not granted")
  TeamScopeUnavailable = AppError.define(:forbidden, "TEAM_SCOPE_UNAVAILABLE", "Team scope requires a hierarchy provider")

  has_many :users, dependent: :restrict_with_exception
  has_many :role_permissions, -> { order(:resource, :action) }, dependent: :delete_all

  normalizes :name, with: -> { it.strip }
  normalizes :description, with: -> { it.strip.presence }

  validates :name, length: { in: 1..50 }
  validates :description, length: { maximum: 200 }, allow_nil: true
  validate(on: :update) { errors.add(:name, :system_immutable) if is_system && name_changed? }

  # Adds `user_count` (every user holding the role, deleted ones included).
  scope :with_user_count, -> { select("roles.*, (SELECT count(*) FROM users u WHERE u.role_id = roles.id)::int AS user_count") }
  scope :search, ->(term) { where("roles.name ILIKE ?", "%#{sanitize_sql_like(term)}%") }

  class << self
    # The role's grants, cached 60s in Rails.cache. Invalidate on change.
    def grants_for(role_id)
      Rails.cache.fetch(cache_key_for(role_id), expires_in: 60.seconds) do
        RolePermission.where(role_id:).order(:resource, :action).map(&:as_json)
      end
    end

    def invalidate_grants(role_id) = Rails.cache.delete(cache_key_for(role_id))

    private

    def cache_key_for(role_id) = "role-permissions:#{role_id}"
  end

  def rename_allowed?(new_name) = !is_system || new_name.nil? || new_name == name

  def user_count = has_attribute?(:user_count) ? self[:user_count] : users.count

  def ensure_deletable!
    raise SystemImmutable if is_system
    raise InUse if user_count.positive?
  end

  # Saves, turning the unique-name race into NameTaken.
  def save_unique!
    save!
  rescue ActiveRecord::RecordNotUnique
    raise NameTaken
  end

  # Replaces the grants, refusing to strip the last holder of a guarded
  # permission (so nobody can lock every admin out).
  def replace_permissions!(grants)
    raise SystemImmutable if is_system
    kept = grants.map { "#{it[:resource]}.#{it[:action]}" }
    transaction do
      # Row locks on every holder of a guarded permission serialize
      # concurrent edits, so two roles can't both drop the last grant.
      holders = RolePermission.where(resource: Policy::GUARDED.map { it.split(".").first }).lock.to_a
      role_permissions.reload.each do |current|
        key = current.key
        next unless Policy::GUARDED.include?(key) && !kept.include?(key)
        others = holders.count { it.key == key && it.role_id != id }
        raise LastHolder.new(key, message: "No role would be left holding #{key}") if others.zero?
      end
      role_permissions.delete_all
      grants.each { role_permissions.create!(it) }
    end
    self.class.invalidate_grants(id)
    role_permissions.reset
  end

  def grant_for(key) = role_permissions.find { it.key == key }

  def as_json(*)
    {
      id:, name:, description:, isSystem: is_system, requireTwoFactor: require_two_factor,
      userCount: user_count, permissions: role_permissions.map(&:as_json)
    }
  end
end
