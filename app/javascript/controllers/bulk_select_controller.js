import { Controller } from "@hotwired/stimulus"

// Row checkboxes with a "select all" box; shows the bulk bar with the count
// while anything is selected. Checkboxes live inside the bulk form via the
// `form` attribute, so the table can stay outside it.
export default class extends Controller {
  static targets = ["all", "item", "bar", "count"]

  connect() { this.update() }

  toggleAll() {
    this.itemTargets.forEach((box) => { box.checked = this.allTarget.checked })
    this.update()
  }

  update() {
    const selected = this.itemTargets.filter((box) => box.checked).length
    if (this.hasAllTarget) {
      this.allTarget.checked = selected > 0 && selected === this.itemTargets.length
      this.allTarget.indeterminate = selected > 0 && selected < this.itemTargets.length
    }
    if (this.hasBarTarget) this.barTarget.hidden = selected === 0
    if (this.hasCountTarget) this.countTarget.textContent = selected
  }
}
