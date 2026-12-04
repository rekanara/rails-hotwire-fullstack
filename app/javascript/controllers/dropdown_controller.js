import { Controller } from "@hotwired/stimulus"

// Menu toggle with aria-expanded; closes on outside click and Escape.
export default class extends Controller {
  static targets = ["button", "menu"]

  connect() {
    this.outside = (event) => { if (!this.element.contains(event.target)) this.close() }
    this.escape = (event) => { if (event.key === "Escape") { this.close(); this.buttonTarget.focus() } }
  }

  toggle() { this.menuTarget.hidden ? this.open() : this.close() }

  open() {
    this.menuTarget.hidden = false
    this.buttonTarget.setAttribute("aria-expanded", "true")
    document.addEventListener("click", this.outside)
    document.addEventListener("keydown", this.escape)
  }

  close() {
    this.menuTarget.hidden = true
    this.buttonTarget.setAttribute("aria-expanded", "false")
    document.removeEventListener("click", this.outside)
    document.removeEventListener("keydown", this.escape)
  }

  disconnect() { this.close() }
}
