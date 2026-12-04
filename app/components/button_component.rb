# A button, or a link styled as one when `href:` is given.
#
#   render(ButtonComponent.new(variant: :primary, type: :submit)) { "Save" }
#   render(ButtonComponent.new(href: new_admin_user_path, icon: "plus")) { "New user" }
class ButtonComponent < ApplicationComponent
  VARIANTS = {
    primary: "bg-brand-600 text-white hover:bg-brand-700 shadow-xs",
    secondary: "border border-slate-300 bg-white text-slate-800 hover:bg-slate-50 shadow-xs",
    danger: "bg-red-600 text-white hover:bg-red-700 shadow-xs",
    ghost: "text-slate-700 hover:bg-slate-100"
  }.freeze
  SIZES = { sm: "px-2.5 py-1.5 text-xs", md: "px-3.5 py-2 text-sm" }.freeze

  def initialize(variant: :secondary, size: :md, href: nil, type: :button, icon: nil, **options)
    @variant = VARIANTS.fetch(variant)
    @size = SIZES.fetch(size)
    @href = href
    @type = type
    @icon = icon
    @options = options
  end

  def call
    classes = cx("inline-flex items-center justify-center gap-1.5 rounded-md font-medium transition-colors",
                 "disabled:cursor-not-allowed disabled:opacity-50", @variant, @size, @options.delete(:class))
    body = safe_join([ (render(IconComponent.new(@icon, size: 16)) if @icon), content ].compact)
    if @href
      link_to body, @href, class: classes, **@options
    else
      button_tag body, type: @type, class: classes, **@options
    end
  end
end
