# A native <dialog> rendered inside the layout's `modal` Turbo Frame: links
# with data-turbo-frame="modal" load a page that renders this component, the
# Stimulus `modal` controller opens it, and Esc / the close button / a
# successful form submit close it. Focus is trapped by the browser.
class ModalComponent < ApplicationComponent
  renders_one :footer

  def initialize(title:, size: :md)
    @title = title
    @width = { md: "max-w-lg", lg: "max-w-3xl" }.fetch(size)
  end
end
