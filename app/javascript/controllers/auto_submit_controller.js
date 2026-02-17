import { Controller } from "@hotwired/stimulus"

// Auto-submits the parent form when an input value changes.
// Used for inline <select> elements that should save immediately on change.
export default class extends Controller {
  submit() {
    this.element.closest("form").requestSubmit()
  }
}
