import { Controller } from "@hotwired/stimulus"

// Off-canvas sidebar on small screens. Closed, it is also invisible, so
// keyboard and screen-reader users don't land on links they can't see.
export default class extends Controller {
  static targets = ["panel", "backdrop"]
  static closed = ["-translate-x-full", "max-lg:invisible"]

  open() {
    this.panelTarget.classList.remove(...this.constructor.closed)
    this.backdropTarget.hidden = false
  }

  close() {
    this.panelTarget.classList.add(...this.constructor.closed)
    this.backdropTarget.hidden = true
  }

  closeOnEscape(event) {
    if (event.key === "Escape") this.close()
  }
}
