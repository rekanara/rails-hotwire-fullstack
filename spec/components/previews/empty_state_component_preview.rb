class EmptyStateComponentPreview < ViewComponent::Preview
  def default = render(EmptyStateComponent.new(title: "No announcements yet.", description: "Published ones appear here.", icon: "megaphone"))
end
