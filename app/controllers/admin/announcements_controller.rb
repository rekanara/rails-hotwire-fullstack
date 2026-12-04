module Admin
  # Writing, pinning and publishing announcements. The first publish
  # notifies every active user (Announcement#broadcast_once).
  class AnnouncementsController < ApplicationController
    requires_permission "announcements.manage"
    before_action :set_announcement, only: %i[edit update destroy]

    def index
      @page, @per = page_params
      rel = Announcement.all
      rel = rel.where(status: params[:status]) if params[:status].in?(Announcement::STATUSES)
      rel = rel.search(params[:q].to_s.strip.first(100)) if params[:q].present?
      @total = rel.count
      @announcements = rel.feed.includes(:author).limit(@per).offset((@page - 1) * @per)
    end

    def new
      @announcement = Announcement.new(status: "draft")
    end

    def create
      @announcement = Announcement.new(announcement_params.merge(author_id: Current.user_id))
      return render(:new, status: :unprocessable_content) unless @announcement.save
      audit "announcement.create", "announcement", @announcement.id, after: snapshot
      redirect_to admin_announcements_path, notice: t(".created"), status: :see_other
    end

    def edit; end

    def update
      before = snapshot
      @announcement.image.detach if params.dig(:announcement, :remove_image) == "1"
      return render(:edit, status: :unprocessable_content) unless @announcement.update(announcement_params)
      audit "announcement.update", "announcement", @announcement.id, before:, after: snapshot
      redirect_to admin_announcements_path, notice: t(".updated"), status: :see_other
    end

    def destroy
      @announcement.destroy!
      audit "announcement.delete", "announcement", @announcement.id, before: snapshot
      redirect_to admin_announcements_path, notice: t(".deleted"), status: :see_other
    end

    private

    def set_announcement = @announcement = Announcement.find(params[:id])

    def announcement_params = params.expect(announcement: %i[title content status is_pinned image image_url])

    def snapshot = @announcement.slice(:title, :status, :is_pinned, :image_url).merge(content: @announcement.plain_text.first(500))
  end
end
