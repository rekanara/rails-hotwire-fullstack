# "Showing 21–40 of 95" with previous / next and nearby page links. Links
# keep the current query string, so filters and sorting survive paging.
class PaginationComponent < ApplicationComponent
  def initialize(page:, per:, total:, params:)
    @page = page
    @per = per
    @total = total
    @params = params
  end

  def pages = [ (@total + @per - 1) / @per, 1 ].max
  def render? = @total.positive?

  def call
    from = (@page - 1) * @per + 1
    to = [ @page * @per, @total ].min
    tag.nav(class: "flex flex-wrap items-center justify-between gap-3 border-t border-slate-100 px-4 py-3 text-sm", "aria-label": t("pagination.label")) do
      safe_join([
        tag.p(t("pagination.summary", from:, to:, total: @total), class: "text-slate-600"),
        tag.div(class: "flex items-center gap-1") { safe_join(links) }
      ])
    end
  end

  private

  def links
    window = ([ 1, @page - 2 ].max..[ pages, @page + 2 ].min).to_a
    [ step(@page - 1, t("pagination.previous"), @page > 1), *window.map { number(it) }, step(@page + 1, t("pagination.next"), @page < pages) ]
  end

  def url(page) = "?#{@params.merge(page:).to_query}"
  def base = "rounded-md px-2.5 py-1 text-sm"

  def step(page, label, enabled)
    return tag.span(label, class: cx(base, "text-slate-400"), "aria-disabled": "true") unless enabled
    link_to label, url(page), class: cx(base, "text-slate-700 hover:bg-slate-100"), rel: page < @page ? "prev" : "next"
  end

  def number(page)
    return tag.span(page, class: cx(base, "bg-brand-600 font-semibold text-white"), "aria-current": "page") if page == @page
    link_to page, url(page), class: cx(base, "text-slate-700 hover:bg-slate-100"), "aria-label": t("pagination.page", page:)
  end
end
