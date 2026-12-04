class AuditLog < ApplicationRecord
  # Dropped at any depth before an entry is written.
  SENSITIVE = %w[passwordHash password_hash password tokenHash token accessToken refreshToken backupCodes currentPassword
                 newPassword manualKey otpauthUrl key secret].freeze
  EXPORT_LIMIT = 10_000

  belongs_to :actor, class_name: "User", optional: true

  # Records a mutation by the current caller. A failed write is logged, never
  # raised: an audit hiccup must not fail the action.
  def self.record(action, entity_type, entity_id, before: nil, after: nil)
    create!(actor_id: Current.user_id, action:, entity_type:, entity_id: entity_id.to_s, ip_address: Current.ip_address,
            before: redact(before), after: redact(after), created_at: Time.current)
  rescue ActiveRecord::ActiveRecordError => e
    Rails.logger.error("audit write failed: #{action}: #{e.message}")
  end

  def self.redact(value)
    return if value.nil?
    strip = lambda do |v|
      case v
      when Hash then v.reject { |k, _| SENSITIVE.include?(k.to_s) }.transform_values(&strip)
      when Array then v.map(&strip)
      else v
      end
    end
    strip.(JSON.parse(value.to_json))
  end

  # Filters: actor_id, user_id (did it or had it done), entity_type,
  # entity_id, action (substring), from (inclusive), to (exclusive).
  scope :filtered, lambda { |f|
    rel = all
    rel = rel.where(actor_id: f[:actor_id]) if f[:actor_id]
    rel = rel.where(entity_type: f[:entity_type]) if f[:entity_type]
    rel = rel.where(entity_id: f[:entity_id]) if f[:entity_id]
    rel = rel.where("audit_logs.action LIKE ?", "%#{sanitize_sql_like(f[:action])}%") if f[:action]
    rel = rel.where("audit_logs.actor_id = :id OR (audit_logs.entity_type = 'user' AND audit_logs.entity_id = :id::text)", id: f[:user_id]) if f[:user_id]
    rel = rel.where(created_at: f[:from]..) if f[:from]
    rel = rel.where(created_at: ...f[:to]) if f[:to]
    rel.order(created_at: :desc, id: :desc)
  }

  def self.entity_types = distinct.order(:entity_type).pluck(:entity_type)

  def self.csv(logs)
    rows = logs.limit(EXPORT_LIMIT).includes(:actor).map do |log|
      [ log.created_at, log.action, log.entity_type, log.entity_id, log.actor_id.to_s, log.actor&.email, log.ip_address,
        log.before.to_json, log.after.to_json ]
    end
    Spreadsheet.csv([ %w[createdAt action entityType entityId actorUserId actorEmail ipAddress before after], *rows ])
  end
end
