# Notifies every active user about a freshly published announcement. Safe to
# retry: the dedupe key keeps it to one notification per user.
class AnnouncementBroadcastJob < ApplicationJob
  queue_as :default

  def perform(announcement_id)
    announcement = Announcement.find_by(id: announcement_id) or return
    Notifier.notify_all_active(
      kind: "announcement", title: announcement.title, body: announcement.preview,
      data: { modules: "announcement", id: announcement.id }, dedupe_key: "announcement:#{announcement.id}",
      image_url: announcement.image_link
    )
  end
end
