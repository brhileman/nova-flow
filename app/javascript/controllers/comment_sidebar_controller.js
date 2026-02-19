import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["sidebar"]

  toggle() {
    if (this.hasSidebarTarget) {
      this.sidebarTarget.classList.toggle("hidden")
    }
  }

  close() {
    if (this.hasSidebarTarget) {
      this.sidebarTarget.classList.add("hidden")
    }
  }
}
