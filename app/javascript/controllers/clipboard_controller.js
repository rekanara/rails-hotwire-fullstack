import { Controller } from "@hotwired/stimulus"

// Copies the source's text and confirms on the button for a moment.
export default class extends Controller {
  static targets = ["source", "button"]
  static values = { copied: String }

  async copy() {
    await navigator.clipboard.writeText(this.sourceTarget.value || this.sourceTarget.textContent.trim())
    const label = this.buttonTarget.textContent
    this.buttonTarget.textContent = this.copiedValue
    setTimeout(() => { this.buttonTarget.textContent = label }, 1500)
  }
}
