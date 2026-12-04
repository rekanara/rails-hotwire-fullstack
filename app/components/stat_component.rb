# A dashboard number with a label.
class StatComponent < ApplicationComponent
  def initialize(label:, value:, icon:, href: nil)
    @label = label
    @value = value
    @icon = icon
    @href = href
  end

  def call
    body = safe_join([
      tag.div(render(IconComponent.new(@icon)), class: "rounded-md bg-brand-50 p-2.5 text-brand-700"),
      tag.div { safe_join([ tag.p(@label, class: "text-sm text-slate-600"), tag.p(@value, class: "text-2xl font-semibold text-slate-900") ]) }
    ])
    classes = "flex items-center gap-4 rounded-lg border border-slate-200 bg-white p-5 shadow-xs"
    @href ? link_to(body, @href, class: cx(classes, "hover:border-brand-500")) : tag.div(body, class: classes)
  end
end
