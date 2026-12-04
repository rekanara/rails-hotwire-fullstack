# Flash messages as dismissible toasts (Stimulus `toast` controller hides
# them after a few seconds). Announced to screen readers via role=status/alert.
class FlashComponent < ApplicationComponent
  TONES = { notice: "border-emerald-200 bg-emerald-50 text-emerald-900", alert: "border-red-200 bg-red-50 text-red-900" }.freeze

  def initialize(flash:)
    @messages = flash.to_h.symbolize_keys.slice(*TONES.keys).compact_blank
  end

  def render? = @messages.any?

  def call
    safe_join(@messages.map do |type, message|
      tag.div(class: cx("pointer-events-auto flex items-start gap-3 rounded-md border px-4 py-3 text-sm shadow-md", TONES[type]),
              role: type == :alert ? "alert" : "status", data: { controller: "toast" }) do
        safe_join([
          tag.p(message, class: "flex-1 whitespace-pre-line"),
          button_tag(render(IconComponent.new("x", size: 16)), type: :button, class: "opacity-70 hover:opacity-100",
            "aria-label": t("common.dismiss"), data: { action: "toast#dismiss" })
        ])
      end
    end)
  end
end
