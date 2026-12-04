class PaginationComponentPreview < ViewComponent::Preview
  def default(page: 3, per: 20, total: 195) = render(PaginationComponent.new(page: page.to_i, per: per.to_i, total: total.to_i, params: { q: "ali" }))
end
