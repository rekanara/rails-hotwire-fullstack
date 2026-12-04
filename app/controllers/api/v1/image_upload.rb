module Api
  module V1
    # Multipart image uploads (field `image` or `file`) stored as Active
    # Storage blobs. The returned URL can be sent back in a JSON body
    # (settings logoUrl, announcement imageUrl) to attach that blob.
    module ImageUpload
      ImageRequired = AppError.define(:bad_request, "IMAGE_REQUIRED", "Image file is required")
      InvalidImage = AppError.define(:bad_request, "INVALID_IMAGE", "Image must be a JPEG, PNG or WebP file")
      ImageTooLarge = AppError.define(:content_too_large, "IMAGE_TOO_LARGE", "Image is too large")

      private

      def uploaded_image(field, max_bytes: 5.megabytes, too_large: ImageTooLarge, invalid: InvalidImage)
        file = params[field]
        raise ImageRequired unless file.respond_to?(:read) && file.size.positive?
        raise too_large if file.size > max_bytes
        type = Marcel::MimeType.for(file.tempfile, name: file.original_filename)
        raise invalid unless ImageValidator::TYPES.include?(type)
        ActiveStorage::Blob.create_and_upload!(io: file, filename: file.original_filename.presence || "image", content_type: type)
      end
    end
  end
end
