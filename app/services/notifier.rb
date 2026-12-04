# Writes in-app notifications (one per user per dedupe key), streams them to
# open browser tabs and pushes them to mobile devices. Failures are logged;
# they never fail the caller.
module Notifier
  USER_BATCH = 500
  DEVICE_PAGE = 1000

  module_function

  # kind: system | security | admin | announcement
  def notify(user_ids, kind:, title:, body:, dedupe_key:, data: {}, image_url: nil)
    user_ids.uniq.each_slice(USER_BATCH) do |batch|
      deliver(batch, kind:, title:, body:, dedupe_key:, data: data.to_h.transform_values(&:to_s), image_url:)
    rescue StandardError => e
      Rails.logger.error("notify failed: #{dedupe_key}: #{e.message}")
      Rails.error.report(e, handled: true)
    end
  end

  # Pages through every active user.
  def notify_all_active(**message)
    User.kept.where(is_active: true).in_batches(of: USER_BATCH) do |batch|
      notify(batch.order(:id).pluck(:id), **message)
    end
  end

  def deliver(user_ids, kind:, title:, body:, dedupe_key:, data:, image_url:)
    now = Time.current
    rows = user_ids.map { { id: SecureRandom.uuid_v7, user_id: it, kind:, title:, body:, data:, dedupe_key:, created_at: now, updated_at: now } }
    inserted = Notification.insert_all(rows, unique_by: %i[user_id dedupe_key], returning: :id).rows.flatten
    return if inserted.empty?

    Notification.includes(:user).where(id: inserted).each(&:broadcast_created)
    push(Notification.where(id: inserted).pluck(:user_id), title:, body:, image_url:, data:)
  end

  def push(user_ids, **message)
    client = PushClient.instance
    return unless client && AppSetting.current.push_notifications_enabled

    Device.joins(:user).where(user_id: user_ids, users: { is_active: true, notification_push_enabled: true })
      .in_batches(of: DEVICE_PAGE) do |devices|
        dead = client.send_to(devices.pluck(:token), **message)
        Device.where(token: dead).delete_all if dead.any?
      end
  end
end
