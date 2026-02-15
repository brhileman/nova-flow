import { Controller } from "@hotwired/stimulus"

// Handles the build log panel interactions:
// - Shows "Agent is thinking..." indicator whenever the agent is actively working
//   (execution_in_progress) and messages are present.
// - Hides the indicator when the build completes.
// - Shows the indicator immediately on followup submit for responsive UX.
// - Manages scroll position.
export default class extends Controller {
  static targets = ["input", "typingIndicator", "scrollContainer"]

  connect() {
    // Listen for Turbo Stream updates at document level.
    // turbo:before-stream-render fires on the <turbo-stream> element and
    // bubbles to the document — it does NOT pass through the target element,
    // so a data-action on the messages div would never fire.
    this.boundSyncIndicator = this.syncIndicatorAfterUpdate.bind(this)
    document.addEventListener("turbo:before-stream-render", this.boundSyncIndicator)
  }

  disconnect() {
    document.removeEventListener("turbo:before-stream-render", this.boundSyncIndicator)
  }

  // Called when the followup form is submitted
  sendMessage(event) {
    const input = this.inputTarget
    const message = input.value.trim()

    if (!message) {
      event.preventDefault()
      return
    }

    // Show typing indicator immediately for responsive UX
    // (before the server round-trip completes)
    this.showTypingIndicator()

    // Clear the input after a brief delay (allows form to submit first)
    setTimeout(() => {
      input.value = ""
      input.style.height = "auto"
    }, 100)
  }

  showTypingIndicator() {
    if (this.hasTypingIndicatorTarget) {
      this.typingIndicatorTarget.classList.remove("hidden")
      this.scrollToBottom()
    }
  }

  hideTypingIndicator() {
    if (this.hasTypingIndicatorTarget) {
      this.typingIndicatorTarget.classList.add("hidden")
    }
  }

  // After any Turbo Stream render, sync the typing indicator with the
  // current request status.  Uses a short delay so the DOM has been
  // updated before we query it.
  syncIndicatorAfterUpdate() {
    setTimeout(() => {
      const hasMessages = this.getMessageCount() > 0
      const inProgress = this.isExecutionInProgress()

      if (inProgress && hasMessages) {
        // Agent is working and there are messages — show indicator
        this.showTypingIndicator()
      } else if (!inProgress) {
        // Build finished (completed / plan_ready / etc.) — hide indicator
        this.hideTypingIndicator()
      }
      // If in_progress but no messages yet, leave indicator as-is;
      // the "Agent is starting..." empty-state spinner handles that case.

      this.scrollToBottom()
    }, 150)
  }

  // Read request status from the hidden element shared with the polling controller
  isExecutionInProgress() {
    const statusEl = document.querySelector("[id^='request_status_value_']")
    const status = statusEl?.dataset?.status || ""
    return status === "execution_in_progress"
  }

  getMessageCount() {
    return this.element.querySelectorAll("[data-message-role]").length
  }

  scrollToBottom() {
    if (this.hasScrollContainerTarget) {
      this.scrollContainerTarget.scrollTop = this.scrollContainerTarget.scrollHeight
    }
  }
}
