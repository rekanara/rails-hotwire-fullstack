class StatComponentPreview < ViewComponent::Preview
  def default = render(StatComponent.new(label: "Active users", value: 42, icon: "users"))
  def as_link = render(StatComponent.new(label: "Unread notifications", value: 3, icon: "bell", href: "#"))
end
