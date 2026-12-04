module Admin
  # App settings and branding (name, logo, banner, contact, email footer).
  class SettingsController < ApplicationController
    requires_permission "settings.manage"

    def show
      @settings = AppSetting.current
    end

    def update
      @settings = AppSetting::Document.new(params.expect(settings: AppSetting::Document.attribute_names.map(&:to_sym)))
      images = params.fetch(:settings, {}).permit(:logo, :banner, :remove_logo, :remove_banner).to_h.symbolize_keys
      images[:remove_logo] = images[:remove_logo] == "1"
      images[:remove_banner] = images[:remove_banner] == "1"
      AppSetting.replace!(@settings, **images)
      redirect_to admin_settings_path, notice: t(".saved"), status: :see_other
    rescue ActiveModel::ValidationError
      render :show, status: :unprocessable_content
    rescue ActiveRecord::RecordInvalid => e
      e.record.errors.each { @settings.errors.add(it.attribute, it.message) }
      render :show, status: :unprocessable_content
    end
  end
end
