# An in-app notification. New rows are pushed live to the user's open tabs
# over Turbo Streams (the bell badge and the dropdown list).
class Notification < ApplicationRecord
  NotFound = AppError.define(:not_found, "NOTIFICATION_NOT_FOUND", "Notification not found")
  KINDS = %w[system security admin announcement].freeze
  BELL_SIZE = 8

  belongs_to :user

  scope :unread, -> { where(read_at: nil) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  def read? = read_at.present?
  def mark_read! = (update!(read_at: Time.current) unless read?)

  def self.mark_all_read!(user)
    user.notifications.unread.update_all(read_at: Time.current)
    broadcast_badge(user)
  end

  # The stream a user's pages subscribe to (layouts/_notification_bell).
  def self.stream(user) = [ user, :notifications ]

  def self.broadcast_badge(user)
    Turbo::StreamsChannel.broadcast_replace_to(stream(user), target: "notification_badge",
      partial: "notifications/badge", locals: { count: user.notifications.unread.count })
  end

  # Prepends the row to the bell list and refreshes the badge, rendered in
  # the recipient's language.
  def broadcast_created
    I18n.with_locale(user.locale) do
      Turbo::StreamsChannel.broadcast_prepend_to(self.class.stream(user), target: "notification_items",
        partial: "notifications/notification", locals: { notification: self })
      self.class.broadcast_badge(user)
    end
  end
end
