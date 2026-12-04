module Api
  module V1
    module Account
      class AvatarsController < Api::BaseController
        include ImageUpload

        Invalid = AppError.define(:bad_request, "INVALID_AVATAR", "Avatar must be an image up to 2MB")

        def create
          blob = uploaded_image(:file, max_bytes: User::AVATAR_MAX_BYTES, too_large: Invalid, invalid: Invalid)
          current_user.update!(avatar: blob)
          url = Json.blob_url(current_user.avatar)
          AuditLog.record("account.avatar.update", "user", current_user.id, after: { avatarUrl: url })
          render_created avatarUrl: url
        rescue ImageRequired
          raise Invalid
        end
      end
    end
  end
end
