# Branded transactional mail in the recipient's language. The brand (name,
# logo, footer, contact) comes from the app settings at send time.
class ApplicationMailer < ActionMailer::Base
  self.delivery_job = MailDeliveryJob
  layout "mailer"
  helper_method :brand, :brand_logo_url

  around_action :with_recipient_locale

  private

  def brand = @brand ||= AppSetting.current

  def brand_logo_url
    logo = AppSetting.find_by(id: AppSetting::ROW_ID)&.logo
    rails_blob_url(logo) if logo&.attached?
  end

  def with_recipient_locale(&)
    I18n.with_locale(params&.dig(:user)&.locale || I18n.default_locale, &)
  end

  # Sends multipart text + branded HTML from the locale keys under
  # `<mailer>.<action>`: subject, heading, paragraph, button, note (all
  # interpolated with `vars`). `url` makes the button, `code` a code box.
  def branded_mail(to:, url: nil, code: nil, **vars)
    t = ->(key) { I18n.t("#{mailer_name}.#{action_name}.#{key}", **vars, code:, app_name: brand.app_name, default: nil) }
    @content = { heading: t.(:heading), paragraphs: [ t.(:paragraph) ].compact, button_text: t.(:button), button_url: url, code:, note: t.(:note) }
    @text = [ t.(:heading), *@content[:paragraphs], url, code, t.(:note), footer_text ].compact.join("\n\n")
    headers = { to:, subject: t.(:subject), from: email_address_with_name(Rails.configuration.app.smtp_from, brand.app_name) }
    headers[:reply_to] = brand.support_email if brand.support_email
    mail(headers) do |format|
      format.text { render plain: @text }
      format.html { render "layouts/branded" }
    end
  end

  def footer_text
    return brand.email_footer if brand.email_footer
    I18n.t("mailer.contact", email: brand.support_email) if brand.support_email
  end

  # "30 menit", "7 hari"
  def localized(duration)
    [ [ 1.day, :days ], [ 1.hour, :hours ], [ 1.minute, :minutes ] ].each do |size, unit|
      next unless duration >= size && (duration % size).zero?
      return I18n.t("datetime.distance_in_words.x_#{unit}", count: (duration / size).to_i)
    end
    I18n.t("datetime.distance_in_words.x_seconds", count: duration.to_i)
  end
end
