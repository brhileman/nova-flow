import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["trigger", "content", "autofocus"]

  toggle() {
    this.triggerTarget.classList.toggle("hidden")
    this.contentTarget.classList.toggle("hidden")
    this.contentTarget.classList.toggle("flex")

    if (!this.contentTarget.classList.contains("hidden") && this.hasAutofocusTarget) {
      this.autofocusTarget.focus()
    }
  }
}
