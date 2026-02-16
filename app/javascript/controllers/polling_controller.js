import { Controller } from "@hotwired/stimulus"

// Polls for updates when agent is working (*_in_progress states)
// Server checks agent status and auto-transitions to *_review when complete
// PR status updates arrive in real time via ActionCable (webhook → broadcast)
// Restarts polling when user sends follow-up (status goes back to *_in_progress)
export default class extends Controller {
  static values = {
    url: String,
    requestId: Number,
    interval: { type: Number, default: 10000 },     // 10 seconds (normal)
    fastInterval: { type: Number, default: 3000 }    // 3 seconds (after followup)
  }

  connect() {
    this.boundHandleStreamRender = this.handleStreamRender.bind(this)
    this.fastPollCount = 0
    this.maxFastPolls = 10  // 10 fast polls × 3s = 30s of fast polling
    this.isFastPolling = false
    this.isSettling = false
    this.settleCount = 0
    this.maxSettlePolls = 8  // 8 polls × 3s = 24s of settling after completion
    this.previousStatus = this.getStatus()
    this.startPollingIfNeeded()
    
    // Listen for Turbo stream updates to detect status changes
    document.addEventListener("turbo:before-stream-render", this.boundHandleStreamRender)
  }

  disconnect() {
    this.stopPolling()
    document.removeEventListener("turbo:before-stream-render", this.boundHandleStreamRender)
  }

  handleStreamRender(event) {
    // Only respond to stream updates for THIS request
    // Check if the target matches one of our request-specific IDs
    const target = event.target?.getAttribute?.("target") || ""
    if (!target.endsWith(`_${this.requestIdValue}`)) {
      return // Ignore updates for other requests
    }
    
    // After any Turbo stream update for this request, re-evaluate polling
    setTimeout(() => {
      const newStatus = this.getStatus()
      
      // Detect transition TO *_in_progress (user just sent a followup)
      // and enable fast polling for quicker feedback
      if (newStatus.endsWith("_in_progress") && !this.previousStatus.endsWith("_in_progress")) {
        this.enableFastPolling()
      }
      
      // Detect transition to a post-execution state — enable settling to pick up webhook data
      // (GitHub sends PR status, CI results, etc. within seconds of build completion)
      const postExecStates = ["in_review", "changes_requested", "merged", "closed", "completed"]
      const wasInProgress = this.previousStatus.endsWith("_in_progress")
      if (postExecStates.includes(newStatus) && wasInProgress) {
        this.enableSettling()
      }
      
      this.previousStatus = newStatus
      this.evaluatePolling()
    }, 100)
  }

  evaluatePolling() {
    if (this.shouldPoll()) {
      this.startPollingIfNeeded()
    } else {
      this.stopPolling()
    }
  }

  // Enable fast polling mode (3s intervals) for quicker feedback after a followup.
  // Automatically falls back to normal interval after maxFastPolls cycles.
  enableFastPolling() {
    this.isFastPolling = true
    this.fastPollCount = 0
    // Restart polling with the fast interval
    this.stopPolling()
    // startPollingIfNeeded will pick up the fast interval via currentInterval()
  }

  // Enable settling mode — brief fast polling after build completes
  // to pick up GitHub webhook data (PR status, CI, title, etc.)
  enableSettling() {
    console.log(`[Request ${this.requestIdValue}] Build completed, settling to pick up webhook data`)
    this.isSettling = true
    this.settleCount = 0
    // Restart polling (shouldPoll will return true during settling)
    this.stopPolling()
    this.startPollingIfNeeded()
  }

  // Returns the current polling interval based on fast/normal/settling mode
  currentInterval() {
    if (this.isFastPolling && this.fastPollCount < this.maxFastPolls) {
      return this.fastIntervalValue
    }
    if (this.isSettling && this.settleCount < this.maxSettlePolls) {
      return this.fastIntervalValue
    }
    return this.intervalValue
  }

  startPollingIfNeeded() {
    if (this.shouldPoll() && !this.polling) {
      console.log(`[Request ${this.requestIdValue}] Starting polling - status:`, this.getStatus(),
        this.isFastPolling ? '(fast mode)' : '(normal mode)')
      // Poll immediately, then every interval
      this.poll()
      this.polling = setInterval(() => {
        this.poll()

        // Track fast poll count and downgrade to normal interval when exhausted
        if (this.isFastPolling) {
          this.fastPollCount++
          if (this.fastPollCount >= this.maxFastPolls) {
            console.log(`[Request ${this.requestIdValue}] Fast polling exhausted, switching to normal interval`)
            this.isFastPolling = false
            // Restart with normal interval
            this.stopPolling()
            this.startPollingIfNeeded()
          }
        }

        // Track settling count and stop when exhausted
        if (this.isSettling) {
          this.settleCount++
          if (this.settleCount >= this.maxSettlePolls) {
            console.log(`[Request ${this.requestIdValue}] Settling complete, stopping polling`)
            this.isSettling = false
            this.stopPolling()
          }
        }
      }, this.currentInterval())
    }
  }

  stopPolling() {
    if (this.polling) {
      console.log(`[Request ${this.requestIdValue}] Stopping polling - status:`, this.getStatus())
      clearInterval(this.polling)
      this.polling = null
    }
  }

  getStatus() {
    // Read status from the request-specific hidden element
    const wrapper = document.getElementById(`request_status_value_${this.requestIdValue}`)
    if (!wrapper) return ""
    
    // Check wrapper first, then child element
    if (wrapper.dataset?.status) return wrapper.dataset.status
    const inner = wrapper.querySelector("[data-status]")
    return inner?.dataset?.status || ""
  }

  shouldPoll() {
    // Poll for *_in_progress states (agent is actively working)
    const status = this.getStatus()
    if (status && status.endsWith("_in_progress")) return true
    // Also poll during settling phase (picking up webhook data after completion)
    if (this.isSettling && this.settleCount < this.maxSettlePolls) return true
    return false
  }

  async poll() {
    if (!this.urlValue) return

    try {
      // Capture focus state before Turbo replaces DOM elements
      const focusState = this.captureFocusState()

      const response = await fetch(this.urlValue, {
        headers: {
          "Accept": "text/vnd.turbo-stream.html",
          "X-Requested-With": "XMLHttpRequest"
        }
      })

      if (response.ok) {
        const html = await response.text()
        Turbo.renderStreamMessage(html)

        // Restore focus after DOM update so typing isn't interrupted
        if (focusState) {
          requestAnimationFrame(() => this.restoreFocusState(focusState))
        }
      }
    } catch (error) {
      console.error(`[Request ${this.requestIdValue}] Polling error:`, error)
    }
  }

  // Save the active element's identity, value, and cursor position
  captureFocusState() {
    const el = document.activeElement
    if (!el || el === document.body || (el.tagName !== "INPUT" && el.tagName !== "TEXTAREA")) {
      return null
    }

    return {
      selector: this.buildElementSelector(el),
      value: el.value,
      selectionStart: el.selectionStart,
      selectionEnd: el.selectionEnd
    }
  }

  // Build a selector that can find the equivalent element after DOM replacement.
  // Prefers Stimulus data-*-target attributes since they uniquely identify inputs.
  buildElementSelector(el) {
    if (el.id) return `#${el.id}`

    // Use Stimulus target data attributes (e.g. data-chat-target="input")
    for (const attr of el.attributes) {
      if (attr.name.match(/^data-.*-target$/)) {
        return `${el.tagName.toLowerCase()}[${attr.name}="${attr.value}"]`
      }
    }

    // Fallback: scope by form action + field name
    if (el.name) {
      const form = el.closest("form")
      const action = form?.getAttribute("action")
      if (action) {
        return `form[action="${action}"] ${el.tagName.toLowerCase()}[name="${el.name}"]`
      }
    }

    return null
  }

  // Find the equivalent element after DOM update and restore focus + value
  restoreFocusState(state) {
    if (!state.selector) return

    const el = document.querySelector(state.selector)
    if (!el) return

    // Restore typed text that was lost when the DOM was replaced
    el.value = state.value
    el.focus()

    // Restore cursor / selection position
    try {
      el.setSelectionRange(state.selectionStart, state.selectionEnd)
    } catch (_) {
      // Some input types don't support setSelectionRange
    }
  }
}
