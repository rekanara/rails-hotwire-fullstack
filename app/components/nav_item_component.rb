# A sidebar link; marked current when the path matches.
class NavItemComponent < ApplicationComponent
  def initialize(label:, href:, icon:, active: false)
    @label = label
    @href = href
    @icon = icon
    @active = active
  end

  def call
    classes = cx("flex items-center gap-3 rounded-md px-3 py-2 text-sm font-medium",
                 @active ? "bg-brand-50 text-brand-800" : "text-slate-700 hover:bg-slate-100 hover:text-slate-900")
    link_to safe_join([ render(IconComponent.new(@icon, size: 18)), @label ]), @href, class: classes, "aria-current": (@active ? "page" : nil)
  end
end
