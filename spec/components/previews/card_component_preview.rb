class CardComponentPreview < ViewComponent::Preview
  def default
    render(CardComponent.new(title: "Branding", description: "Shown in the sidebar and emails.")) { "Card body" }
  end

  def with_actions
    render(CardComponent.new(title: "Latest announcements")) do |card|
      card.with_actions { "View all" }
      "Body"
    end
  end

  def unpadded = render(CardComponent.new(padded: false)) { "Edge-to-edge table goes here" }
end
