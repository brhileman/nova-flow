import { Controller } from "@hotwired/stimulus"

// Model selector dropdown for choosing LLM model on agent launch inputs.
// Handles toggle, selection, close-on-outside-click, and updates hidden input + label.
export default class extends Controller {
  static targets = ["menu", "button", "label", "input", "check"]

  connect() {
    this.boundClose = this.closeOnClickOutside.bind(this)
    document.addEventListener("click", this.boundClose)
  }

  disconnect() {
    document.removeEventListener("click", this.boundClose)
  }

  toggle(event) {
    event.stopPropagation()
    this.menuTarget.classList.toggle("hidden")
  }

  select(event) {
    event.stopPropagation()
    const modelId = event.currentTarget.dataset.modelId
    const modelName = event.currentTarget.dataset.modelName

    // Update hidden input
    this.inputTarget.value = modelId

    // Update button label
    this.labelTarget.textContent = modelName

    // Update check marks: hide all, show selected
    this.checkTargets.forEach((check) => {
      if (check.dataset.modelCheckId === modelId) {
        check.classList.remove("hidden")
      } else {
        check.classList.add("hidden")
      }
    })

    // Close menu
    this.menuTarget.classList.add("hidden")
  }

  closeOnClickOutside(event) {
    if (!this.element.contains(event.target)) {
      this.menuTarget.classList.add("hidden")
    }
  }
}
