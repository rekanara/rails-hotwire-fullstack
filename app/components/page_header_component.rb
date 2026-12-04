# The title row of a page, with optional actions on the right.
class PageHeaderComponent < ApplicationComponent
  renders_one :actions

  def initialize(title:, subtitle: nil)
    @title = title
    @subtitle = subtitle
  end

  def call
    tag.div(class: "mb-6 flex flex-wrap items-end justify-between gap-4") do
      safe_join([
        tag.div { safe_join([ tag.h1(@title, class: "text-2xl font-semibold tracking-tight text-slate-900"),
                              (tag.p(@subtitle, class: "mt-1 text-sm text-slate-600") if @subtitle) ].compact) },
        (tag.div(actions, class: "flex flex-wrap items-center gap-2") if actions?)
      ].compact)
    end
  end
end
