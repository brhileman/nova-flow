import { Controller } from "@hotwired/stimulus"

// Handles the "Send to Asana" button on the asana intake review page.
// Posts to the send_to_asana endpoint and renders the Turbo Stream response.
export default class extends Controller {
  static targets = ["button", "label"]
  static values = { url: String }

  async send(event) {
    event.preventDefault()

    if (!this.urlValue) return

    // Show loading state
    if (this.hasButtonTarget) {
      this.buttonTarget.disabled = true
      this.buttonTarget.classList.add("opacity-70")
    }
    if (this.hasLabelTarget) {
      this.labelTarget.textContent = "Sending..."
    }

    try {
      const response = await fetch(this.urlValue, {
        method: "POST",
        headers: {
          "Accept": "text/vnd.turbo-stream.html",
          "X-CSRF-Token": this.csrfToken
        }
      })

      if (response.ok) {
        const html = await response.text()
        Turbo.renderStreamMessage(html)
      } else {
        this.resetButton()
        alert("Failed to send to Asana. Please try again.")
      }
    } catch (error) {
      console.error("[AsanaSend] Error:", error)
      this.resetButton()
      alert("Failed to send to Asana. Please try again.")
    }
  }

  resetButton() {
    if (this.hasButtonTarget) {
      this.buttonTarget.disabled = false
      this.buttonTarget.classList.remove("opacity-70")
    }
    if (this.hasLabelTarget) {
      this.labelTarget.textContent = "Send to Asana"
    }
  }

  get csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content || ""
  }
}
