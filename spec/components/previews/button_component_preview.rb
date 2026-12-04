# Variants, sizes, icons and the link form. Browse at /rails/view_components.
class ButtonComponentPreview < ViewComponent::Preview
  # @param variant select { choices: [primary, secondary, danger, ghost] }
  # @param size select { choices: [sm, md] }
  def default(variant: "primary", size: "md", label: "Save")
    render(ButtonComponent.new(variant: variant.to_sym, size: size.to_sym)) { label }
  end

  def with_icon = render(ButtonComponent.new(variant: :primary, icon: "plus")) { "New user" }
  def as_link = render(ButtonComponent.new(href: "#", icon: "download")) { "Export" }
  def disabled = render(ButtonComponent.new(variant: :primary, disabled: true)) { "Saving…" }
end
