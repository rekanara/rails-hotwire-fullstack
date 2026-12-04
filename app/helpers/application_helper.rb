module ApplicationHelper
  # <title>: "Page · App"
  def page_title(title = nil)
    content_for(:title, title) if title
    [ content_for(:title), brand.app_name ].compact_blank.join(" · ")
  end

  def brand = AppSetting.current

  # The branding row (logo, banner) for this request.
  def brand_record = @brand_record ||= AppSetting.find_by(id: AppSetting::ROW_ID)

  # Localised timestamp with the full value on hover.
  def timestamp(time, format: :short)
    return tag.span("—", class: "text-slate-400") unless time
    tag.time(l(time, format:), datetime: time.iso8601, title: l(time, format: :long))
  end

  def time_ago(time)
    return tag.span("—", class: "text-slate-400") unless time
    tag.time(t("common.ago", time: time_ago_in_words(time)), datetime: time.iso8601, title: l(time, format: :long))
  end

  def status_badge(status, scope)
    render BadgeComponent.for_status(status, t("#{scope}.#{status}"))
  end

  def nav_active?(path) = request.path == path || request.path.start_with?("#{path}/")
end
