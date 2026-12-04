# The dialog opens itself when connected (Stimulus `modal` controller).
class ModalComponentPreview < ViewComponent::Preview
  def default
    render(ModalComponent.new(title: "New role")) do |modal|
      modal.with_footer { "Footer slot" }
      "Form fields go here."
    end
  end
end
