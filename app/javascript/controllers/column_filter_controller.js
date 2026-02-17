import { Controller } from "@hotwired/stimulus"

// Inline column filter dropdown with multi-select checkboxes.
// Attach to a wrapper element containing a filter icon button and dropdown panel.
// Uses fixed positioning so the dropdown escapes overflow-hidden table containers.
export default class extends Controller {
  static targets = ["menu", "checkbox", "trigger"]
  static values = {
    param: String,       // URL param name, e.g. "type_filter" or "stage_filter"
    frame: { type: String, default: "requests_table" }
  }

  connect() {
    this.boundClose = this.closeOnClickOutside.bind(this)
    document.addEventListener("click", this.boundClose)
  }

  disconnect() {
    document.removeEventListener("click", this.boundClose)
  }

  toggle(event) {
    event.stopPropagation()
    event.preventDefault()

    if (this.menuTarget.classList.contains("hidden")) {
      this.positionDropdown()
      this.menuTarget.classList.remove("hidden")
    } else {
      this.menuTarget.classList.add("hidden")
    }
  }

  closeOnClickOutside(event) {
    if (!this.element.contains(event.target) && !this.menuTarget.contains(event.target) && !this.menuTarget.classList.contains("hidden")) {
      this.revertCheckboxes()
      this.menuTarget.classList.add("hidden")
    }
  }

  apply(event) {
    event.preventDefault()
    this.menuTarget.classList.add("hidden")
    this.navigate()
  }

  clear(event) {
    event.preventDefault()
    this.checkboxTargets.forEach(cb => cb.checked = false)
    this.menuTarget.classList.add("hidden")
    this.navigate()
  }

  // Position the dropdown using fixed coordinates relative to the trigger button.
  // This escapes overflow-hidden containers on parent elements.
  positionDropdown() {
    const trigger = this.triggerTarget
    const rect = trigger.getBoundingClientRect()
    const menu = this.menuTarget

    menu.style.position = "fixed"
    menu.style.left = `${rect.left}px`
    menu.style.top = `${rect.bottom + 4}px`

    // Ensure dropdown doesn't go off-screen to the right
    requestAnimationFrame(() => {
      const menuRect = menu.getBoundingClientRect()
      if (menuRect.right > window.innerWidth - 8) {
        menu.style.left = `${window.innerWidth - menuRect.width - 8}px`
      }
    })
  }

  // Build URL with current filter selections and navigate the Turbo Frame
  navigate() {
    const url = new URL(window.location.href)
    const params = url.searchParams

    // Remove existing values for this param
    params.delete(`${this.paramValue}[]`)

    // Add checked values
    const checked = this.checkboxTargets.filter(cb => cb.checked)
    checked.forEach(cb => {
      params.append(`${this.paramValue}[]`, cb.value)
    })

    // Navigate the Turbo Frame
    const frame = document.getElementById(this.frameValue)
    if (frame) {
      frame.src = url.toString()
    } else {
      window.Turbo.visit(url.toString())
    }
  }

  // Revert checkboxes to match the current URL params (used when closing without applying)
  revertCheckboxes() {
    const url = new URL(window.location.href)
    const activeValues = url.searchParams.getAll(`${this.paramValue}[]`)

    this.checkboxTargets.forEach(cb => {
      cb.checked = activeValues.includes(cb.value)
    })
  }
}
