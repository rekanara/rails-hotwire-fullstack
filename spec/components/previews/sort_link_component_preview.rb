class SortLinkComponentPreview < ViewComponent::Preview
  def active = render(SortLinkComponent.new(column: "email", label: "Email", params: { sort: "email", order: "asc" }))
  def inactive = render(SortLinkComponent.new(column: "email", label: "Email", params: {}))
end
