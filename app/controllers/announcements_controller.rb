# The published feed: pinned first, newest next.
class AnnouncementsController < ApplicationController
  requires_permission "announcements.view"

  def index
    @page, @per = page_params(default_per: 10)
    rel = Announcement.published
    rel = rel.search(params[:q].to_s.strip.first(100)) if params[:q].present?
    @total = rel.count
    @announcements = rel.feed.with_rich_text_content.includes(:author, image_attachment: :blob).limit(@per).offset((@page - 1) * @per)
  end

  def show
    @announcement = Announcement.published.includes(:author, image_attachment: :blob).with_rich_text_content_and_embeds.find(params[:id])
  end
end
