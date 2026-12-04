# A sortable column header: toggles asc/desc and shows the direction
# (aria-sort on the <th> is set by the caller via #aria_sort).
class SortLinkComponent < ApplicationComponent
  def initialize(column:, label:, params:, default: "createdAt")
    @column = column
    @label = label
    @params = params
    @current = params[:sort].presence || default
    @order = params[:order] == "asc" ? "asc" : "desc"
  end

  def active? = @current == @column

  def call
    next_order = active? && @order == "desc" ? "asc" : "desc"
    icon = render(IconComponent.new(@order == "asc" ? "arrow-up" : "arrow-down", size: 14)) if active?
    link_to(safe_join([ @label, icon ].compact), "?#{@params.merge(sort: @column, order: next_order, page: 1).to_query}",
      class: "inline-flex items-center gap-1 hover:text-slate-900")
  end
end
