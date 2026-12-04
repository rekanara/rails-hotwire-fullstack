import { Controller } from "@hotwired/stimulus"

// Flash toast: hides itself after a few seconds (alerts stay until dismissed).
export default class extends Controller {
  connect() {
    if (this.element.getAttribute("role") === "status") this.timer = setTimeout(() => this.dismiss(), 5000)
  }

  disconnect() { clearTimeout(this.timer) }

  dismiss() { this.element.remove() }
}
