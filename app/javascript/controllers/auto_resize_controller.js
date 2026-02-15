import { Controller } from "@hotwired/stimulus"

// Auto-resizes a textarea to fit its content, growing on wrap and shrinking when text is removed.
// Also handles Enter-to-submit (Shift+Enter for newlines).
// Usage: Add data-controller="auto-resize" to the textarea element.
//        Add data-action="input->auto-resize#resize keydown.enter->auto-resize#submitOnEnter"
export default class extends Controller {
  connect() {
    this.resize()
  }

  // Called on input event
  resize() {
    this.element.style.height = "auto"
    this.element.style.height = `${this.element.scrollHeight}px`
  }

  // Called on Enter keydown - submits the parent form (Shift+Enter inserts newline)
  submitOnEnter(event) {
    if (event.shiftKey) return // Allow Shift+Enter for newlines

    event.preventDefault()
    const form = this.element.closest("form")
    if (form) {
      form.requestSubmit()
    }
  }
}
