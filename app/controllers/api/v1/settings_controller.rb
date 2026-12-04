module Api
  module V1
    class SettingsController < Api::BaseController
      include ImageUpload

      allow_unauthenticated_access only: :public
      requires_permission "settings.manage", except: :public

      # Branding shown before sign-in.
      def public = render_ok(Json.settings(AppSetting.current).slice(*AppSetting::Document::PUBLIC.map { it.to_s.camelize(:lower) }, "logoUrl", "bannerUrl"))

      def show = render_ok(Json.settings(AppSetting.current))

      # Replaces the whole document: omitted keys fall back to defaults.
      # logoUrl / bannerUrl take a URL from POST settings/image, or null.
      def update
        body = json_object
        document = AppSetting::Document.from_json(body).normalize!
        problems = document.invalid? ? document.errors.map { "#{it.attribute.to_s.camelize(:lower)}: #{it.message}" } : []
        images = {}
        { "logoUrl" => :logo, "bannerUrl" => :banner }.each do |key, name|
          next unless body.key?(key)
          value = body[key]
          next images[:"remove_#{name}"] = true if value.nil?
          next if value == Json.blob_url(AppSetting.find_by(id: AppSetting::ROW_ID)&.public_send(name)) # unchanged
          (images[name] = Json.blob_from_url(value)) || problems << "#{key}: must be a URL from POST /settings/image"
        end
        raise AppError::Validation, problems.join("; ") if problems.any?
        AppSetting.replace!(document, **images)
        render_ok Json.settings(AppSetting.current)
      end

      def image = render_created(url: Json.blob_url(uploaded_image(:image)))
    end
  end
end
