class FlashComponentPreview < ViewComponent::Preview
  def notice = render(FlashComponent.new(flash: { notice: "Settings saved." }))
  def alert = render(FlashComponent.new(flash: { alert: "Email already in use" }))
  def multiline = render(FlashComponent.new(flash: { notice: "2 users deactivated.", alert: "Refused:\nadmin@example.com" }))
end
