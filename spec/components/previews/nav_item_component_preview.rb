class NavItemComponentPreview < ViewComponent::Preview
  def default = render(NavItemComponent.new(label: "Dashboard", href: "#", icon: "home"))
  def active = render(NavItemComponent.new(label: "Users", href: "#", icon: "users", active: true))
end
