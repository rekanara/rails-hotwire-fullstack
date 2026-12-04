# Announcements: drafts, pinning, an optional image, and a notification to
# every active user exactly once, when first published.
class Announcement < ApplicationRecord
  NotFound = AppError.define(:not_found, "ANNOUNCEMENT_NOT_FOUND", "Announcement not found")
  STATUSES = %w[draft published].freeze
  PREVIEW_LENGTH = 140
  IMAGE_MAX_BYTES = 5.megabytes

  belongs_to :author, class_name: "User"
  # has_rich_text copies strict_loading_by_default onto the association,
  # which would refuse even a single record; lists preload it instead
  # (with_rich_text_content).
  has_rich_text :content, strict_loading: false
  has_one_attached :image

  normalizes :title, with: -> { it.strip }
  normalizes :image_url, with: -> { it.strip.presence }

  validates :title, length: { in: 1..200 }
  validates :status, inclusion: { in: STATUSES }
  validates :image_url, length: { maximum: 2048 }, format: { with: %r{\Ahttps?://[^\s/]+(/\S*)?\z}i }, allow_nil: true
  validates :image, image: { max_bytes: IMAGE_MAX_BYTES }
  validate { errors.add(:content, :length_range, min: 1, max: 10_000) unless plain_text.size.between?(1, 10_000) }

  scope :published, -> { where(status: "published") }
  scope :drafts, -> { where(status: "draft") }
  scope :search, lambda { |term|
    pattern = "%#{sanitize_sql_like(term)}%"
    where("announcements.title ILIKE :p OR EXISTS (SELECT 1 FROM action_text_rich_texts rt WHERE rt.record_type = 'Announcement' " \
          "AND rt.record_id = announcements.id AND rt.name = 'content' AND rt.body ILIKE :p)", p: pattern)
  }
  scope :feed, -> { order(is_pinned: :desc).order(Arel.sql("published_at DESC NULLS FIRST")).order(created_at: :desc, id: :desc) }

  # Stamped whenever the announcement becomes published (again).
  before_save { self.published_at = Time.current if published? && (new_record? || will_save_change_to_status?) }
  after_commit :broadcast_once, on: %i[create update], if: -> { published? && notified_at.nil? }

  def published? = status == "published"
  def plain_text = content&.to_plain_text.to_s.strip

  # Flattened whitespace, capped for the notification body.
  def preview
    flat = plain_text.split.join(" ")
    flat.size > PREVIEW_LENGTH ? "#{flat[0, PREVIEW_LENGTH - 1]}…" : flat
  end

  # The uploaded image, else the external URL (absolute, for push payloads).
  def image_link
    return Rails.application.routes.url_helpers.rails_blob_url(image) if image.attached?
    image_url
  end

  private

  # Claimed in SQL so two concurrent publishes notify exactly once; the
  # fan-out runs in a job. Delivery failures never fail the save.
  def broadcast_once
    now = Time.current
    claimed = self.class.where(id:, notified_at: nil, status: "published").update_all(notified_at: now)
    return if claimed.zero?
    self.notified_at = now
    AnnouncementBroadcastJob.perform_later(id)
  end
end
