class IconComponentPreview < ViewComponent::Preview
  # @param name select :names
  def default(name: "bell", size: 24) = render(IconComponent.new(name, size: size.to_i))
  def labelled = render(IconComponent.new("bell", label: "Notifications"))

  private

  def names = IconComponent::PATHS.keys
end
