class BadgeComponentPreview < ViewComponent::Preview
  # @param tone select { choices: [neutral, success, warning, danger, info] }
  def default(tone: "success", label: "Active") = render(BadgeComponent.new(tone: tone.to_sym).with_content(label))
  def for_status = render(BadgeComponent.for_status("invited", "Invited"))
end
