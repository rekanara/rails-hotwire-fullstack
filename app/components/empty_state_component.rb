class EmptyStateComponent < ApplicationComponent
  def initialize(title:, description: nil, icon: "inbox")
    @title = title
    @description = description
    @icon = icon
  end

  def call
    tag.div(class: "flex flex-col items-center px-6 py-12 text-center") do
      safe_join([
        tag.div(render(IconComponent.new(@icon, size: 24)), class: "mb-3 rounded-full bg-slate-100 p-3 text-slate-500"),
        tag.p(@title, class: "text-sm font-medium text-slate-900"),
        (tag.p(@description, class: "mt-1 text-sm text-slate-600") if @description),
        (tag.div(content, class: "mt-4") if content?)
      ].compact)
    end
  end
end
