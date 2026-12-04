# A small status pill. Tones: neutral, success, warning, danger, info.
class BadgeComponent < ApplicationComponent
  TONES = {
    neutral: "bg-slate-100 text-slate-700 ring-slate-200",
    success: "bg-emerald-50 text-emerald-800 ring-emerald-200",
    warning: "bg-amber-50 text-amber-800 ring-amber-200",
    danger: "bg-red-50 text-red-800 ring-red-200",
    info: "bg-brand-50 text-brand-800 ring-brand-100"
  }.freeze

  # Tone for a user status label.
  STATUS_TONES = { "active" => :success, "invited" => :info, "inactive" => :warning, "deleted" => :danger,
                   "published" => :success, "draft" => :neutral, "processed" => :success, "received" => :info,
                   "processing" => :warning, "failed" => :danger, "up" => :success, "down" => :danger }.freeze

  def self.for_status(status, label) = new(tone: STATUS_TONES.fetch(status.to_s, :neutral)).with_content(label)

  def initialize(tone: :neutral, **options)
    @tone = TONES.fetch(tone)
    @options = options
  end

  def call
    tag.span(content, class: cx("inline-flex items-center rounded-full px-2 py-0.5 text-xs font-medium ring-1 ring-inset", @tone), **@options)
  end
end
