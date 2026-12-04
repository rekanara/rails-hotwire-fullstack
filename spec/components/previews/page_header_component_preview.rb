class PageHeaderComponentPreview < ViewComponent::Preview
  def default = render(PageHeaderComponent.new(title: "Users", subtitle: "Invite, edit and deactivate accounts."))

  def with_actions
    render(PageHeaderComponent.new(title: "Users")) do |header|
      header.with_actions { "Actions slot" }
    end
  end
end
