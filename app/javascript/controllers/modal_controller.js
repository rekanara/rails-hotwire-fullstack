import { Controller } from "@hotwired/stimulus"

// A native <dialog> loaded into the "modal" Turbo Frame: opens as soon as it
// arrives, closes on Esc / the close button / a successful form submit, and
// empties the frame when closed so the next link loads fresh.
export default class extends Controller {
  connect() { this.element.showModal() }

  close() { this.element.close() }

  closeOnSuccess(event) {
    if (event.detail.success && !event.detail.fetchResponse?.response?.headers.get("Content-Type")?.includes("turbo-stream")) this.close()
  }

  reset() {
    const frame = this.element.closest("turbo-frame")
    if (frame) { frame.removeAttribute("src"); frame.innerHTML = "" }
  }
}
