import { Controller } from "@hotwired/stimulus"

// Submits a filter form as the user types (debounced) or changes a select.
export default class extends Controller {
  static values = { delay: { type: Number, default: 300 } }

  submit() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.element.requestSubmit(), this.delayValue)
  }

  disconnect() { clearTimeout(this.timer) }
}
