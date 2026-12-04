# A push (FCM) registration: one token per (user, device). Mobile apps
# register through the JSON API; users see and remove them on their profile.
class Device < ApplicationRecord
  belongs_to :user

  validates :device_id, length: { in: 1..191 }
  validates :token, length: { in: 1..1024 }

  # Moves the token to (user, device_id), removing it from any other owner.
  def self.register!(user, device_id:, token:, info:)
    transaction do
      where(token:).where.not(user_id: user.id, device_id:).delete_all
      upsert({ id: SecureRandom.uuid_v7, user_id: user.id, device_id:, token:, info: },
             unique_by: %i[user_id device_id], update_only: %i[token info])
    end
  end

  def label = [ info["model"] || info["name"], info["platform"] || info["os"] ].compact.join(" · ").presence || device_id
end
