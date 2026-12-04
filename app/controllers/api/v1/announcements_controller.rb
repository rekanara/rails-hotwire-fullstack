module Api
  module V1
    # Readers (announcements.view) see published ones; managers see drafts too.
    class AnnouncementsController < Api::BaseController
      include ImageUpload

      requires_permission "announcements.view", only: %i[index show]
      requires_permission "announcements.manage", except: %i[index show]

      def index = list(Announcement.published)

      def manage_index = list(Announcement.all, status: query_in(:status, Announcement::STATUSES))

      def show = render_ok(Json.announcement(find(Announcement.published)))
      def manage_show = render_ok(Json.announcement(find(Announcement.all)))

      def image
        blob = uploaded_image(:image)
        render_created key: blob.key, url: Json.blob_url(blob)
      end

      def create
        input = validated(**fields.merge(title: { required: true }, content: { required: true }))
        announcement = Announcement.new(
          title: input[:title], content: input[:content], is_pinned: input[:isPinned] || false,
          status: input[:status] || "published", author_id: Current.user_id
        )
        assign_image(announcement, input[:imageUrl])
        announcement.save!
        AuditLog.record("announcement.create", "announcement", announcement.id, after: Json.announcement(announcement))
        render_created Json.announcement(announcement)
      end

      # An omitted field stays untouched; imageUrl: null clears the image.
      def update
        input = validated(**fields)
        raise AppError::Validation, "body: Nothing to update" if input.empty?
        announcement = find(Announcement.all)
        changes = { title: input[:title], content: input[:content], is_pinned: input[:isPinned], status: input[:status] }.compact
        announcement.assign_attributes(changes)
        assign_image(announcement, input[:imageUrl]) if input.key?(:imageUrl)
        announcement.save!
        AuditLog.record("announcement.update", "announcement", announcement.id, after: Json.announcement(announcement))
        render_ok Json.announcement(announcement)
      end

      def destroy
        announcement = find(Announcement.all)
        announcement.destroy!
        AuditLog.record("announcement.delete", "announcement", announcement.id)
        head :no_content
      end

      private

      def fields
        { title: { type: :string }, content: { type: :string }, imageUrl: { url: true, length: 1..2048 },
          isPinned: { type: :boolean }, status: { in: Announcement::STATUSES } }
      end

      # Our own upload URL attaches that blob; any other URL is stored as an
      # external image; nil clears both.
      def assign_image(announcement, url)
        blob = url && Json.blob_from_url(url)
        announcement.image = blob
        announcement.image_url = blob ? nil : url
      end

      def list(scope, status: nil)
        page, limit, search = pagination
        scope = scope.where(status:) if status
        scope = scope.search(search) if search
        rows = scope.includes(:author, image_attachment: :blob).with_rich_text_content.feed.limit(limit).offset((page - 1) * limit)
        render_page rows.map { Json.announcement(it) }, total: scope.count, page:, limit:
      end

      def find(scope) = scope.includes(:author).find_by(id: uuid_param) || raise(Announcement::NotFound)
    end
  end
end
