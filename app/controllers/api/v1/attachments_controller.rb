module Api
  module V1
    # The caller's private files (Active Storage attachments named "files" on
    # the user), handed out as short-lived signed URLs.
    class AttachmentsController < Api::BaseController
      NotFound = AppError.define(:not_found, "ATTACHMENT_NOT_FOUND", "Attachment not found")
      Invalid = AppError.define(:bad_request, "INVALID_ATTACHMENT", "Attachment is missing or too large")
      MAX_BYTES = 10_000_000

      def index = render_ok(files.includes(:blob).order(created_at: :desc).limit(50).map { Json.attachment(it) })

      def create
        file = params[:file]
        raise Invalid unless file.respond_to?(:read) && file.size.between?(1, MAX_BYTES)
        blob = ActiveStorage::Blob.create_and_upload!(io: file, filename: file.original_filename.to_s.first(255).presence || "file",
                                                      identify: true)
        render_created Json.attachment(ActiveStorage::Attachment.create!(name: "files", record: current_user, blob:))
      end

      def destroy
        attachment = files.find_by(id: uuid_param) or raise NotFound
        attachment.purge_later
        head :no_content
      end

      private

      def files = ActiveStorage::Attachment.where(record: current_user, name: "files")
    end
  end
end
