import { Controller } from "@hotwired/stimulus"
import { createLoadingTextRotator } from "utils/loading_messages"
import { filesToApiImages } from "utils/image_helpers"

// Handles the ephemeral intake flow before a Request record is created
// Flow: Input -> Processing -> (if clarification needed) Chat -> Create Request
export default class extends Controller {
  static targets = [
    "inputForm",
    "input",
    "submitButton",
    "processingArea",
    "processingStatus",
    "chatArea",
    "messages",
    "chatInput"
  ]

  static values = {
    projectId: Number,
    requestGroupId: { type: String, default: "" }
  }

  connect() {
    this.agentId = null
    this.pollInterval = null
    this.originalInput = null
    this.loadingTextRotator = null
    this.loadingTextDelayTimeout = null
  }

  disconnect() {
    this.stopPolling()
    this.stopLoadingTextRotation()
  }

  // Called on Enter keydown in the initial textarea - submits the form (Shift+Enter inserts newline)
  handleKeydown(event) {
    if (event.shiftKey) return
    event.preventDefault()
    this.submit(event)
  }

  // Called when user clicks "Submit Request"
  async submit(event) {
    event.preventDefault()

    const input = this.inputTarget.value.trim()
    if (!input) {
      alert("Please describe your request.")
      return
    }

    this.originalInput = input

    // Read selected model from the model-selector hidden input (if present)
    const modelInput = this.element.querySelector('input[name="model"]')
    const model = modelInput ? modelInput.value : ""

    // Read the displayed model name so we can show it on the locked follow-up input
    const modelLabelEl = this.element.querySelector('[data-model-selector-target="label"]')
    this.selectedModelName = modelLabelEl ? modelLabelEl.textContent.trim() : "Auto"

    // Show processing state
    this.showProcessing()

    try {
      // Convert any attached images to base64 for the Cursor API
      const imageFiles = this.getSelectedImageFiles()
      const images = imageFiles.length > 0 ? await filesToApiImages(imageFiles) : []

      const body = { original_input: input }
      if (model) body.model = model
      if (images.length > 0) body.images = images

      const response = await fetch("/intake/start", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": this.csrfToken
        },
        body: JSON.stringify(body)
      })

      const data = await response.json()

      if (!data.success) {
        this.showError(data.error || "Failed to start intake process.")
        return
      }

      this.agentId = data.agent_id
      this.startPolling()
    } catch (error) {
      console.error("Intake start error:", error)
      this.showError("Failed to connect to server. Please try again.")
    }
  }

  // Called when user sends a chat message
  async sendMessage(event) {
    event.preventDefault()

    const message = this.chatInputTarget.value.trim()
    if (!message) return

    // Add user message to UI immediately
    this.addMessage("user", message)
    this.chatInputTarget.value = ""
    this.chatInputTarget.style.height = "auto"

    try {
      const response = await fetch("/intake/message", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": this.csrfToken
        },
        body: JSON.stringify({ message })
      })

      const data = await response.json()

      if (!data.success) {
        this.removeThinkingIndicator()
        this.addMessage("system", `Error: ${data.error}`)
        return
      }

      // Record the current message count so polling can detect stale responses.
      // We need at least one MORE message (the agent's response) beyond the current
      // DOM count before accepting a terminal status like needs_clarification.
      const thinkingEl = document.getElementById("thinking-indicator")
      const currentCount = this.messagesTarget.children.length - (thinkingEl ? 1 : 0)
      this.messageCountAtFollowup = currentCount + 1

      // Show thinking indicator while waiting for agent response
      this.addThinkingIndicator()

      // Restart polling to get the agent's response
      this.startPolling()
    } catch (error) {
      console.error("Send message error:", error)
      this.removeThinkingIndicator()
      this.addMessage("system", "Failed to send message. Please try again.")
    }
  }

  startPolling() {
    this.stopPolling()
    this.poll() // Poll immediately
    this.pollInterval = setInterval(() => this.poll(), 2000)
  }

  stopPolling() {
    if (this.pollInterval) {
      clearInterval(this.pollInterval)
      this.pollInterval = null
    }
  }

  async poll() {
    try {
      const response = await fetch("/intake/poll", {
        method: "GET",
        headers: {
          "Accept": "application/json",
          "X-CSRF-Token": this.csrfToken
        }
      })

      const data = await response.json()

      if (!data.success) {
        console.error("Poll error:", data.error)
        return
      }

      this.updateStatus(data.status)

      // Restore original_input from session if we lost it (e.g., page refresh)
      if (data.original_input && !this.originalInput) {
        this.originalInput = data.original_input
      }

      // Update messages if in chat mode
      if (data.status === "needs_clarification") {
        // Race condition guard: after sending a follow-up, the server may
        // briefly return the stale needs_clarification from the PREVIOUS turn.
        // Don't stop polling until the conversation has actually grown.
        if (this.messageCountAtFollowup && data.messages.length < this.messageCountAtFollowup) {
          return
        }
        this.messageCountAtFollowup = null
        this.updateMessages(data.messages)
        this.showChat()
        this.stopPolling()
      } else if (data.status === "plan_ready") {
        this.messageCountAtFollowup = null
        this.stopPolling()
        this.removeThinkingIndicator()
        this.createRequest(data.plan_content)
      }
      // Keep polling if still processing
    } catch (error) {
      console.error("Poll error:", error)
    }
  }

  updateStatus(status) {
    if (this.hasProcessingStatusTarget) {
      // Don't overwrite the fun rotating messages while processing
      if (status === "processing" && this.loadingTextRotator) return

      const statusMessages = {
        processing: "Agent is analyzing your request...",
        needs_clarification: "Agent needs more information...",
        plan_ready: "Plan is ready! Creating request..."
      }
      this.processingStatusTarget.textContent = statusMessages[status] || status
    }
  }

  updateMessages(messages) {
    // Don't count the thinking indicator as an existing message
    const thinkingEl = document.getElementById("thinking-indicator")
    const existingCount = this.messagesTarget.children.length - (thinkingEl ? 1 : 0)
    const newMessages = messages.slice(existingCount)

    if (newMessages.length > 0) {
      this.removeThinkingIndicator()
    }

    newMessages.forEach(msg => {
      if (msg.type === "assistant_message") {
        this.addMessage("assistant", msg.text)
      } else if (msg.type === "user_message") {
        this.addMessage("user", msg.text)
      }
    })
  }

  addMessage(role, text) {
    const div = document.createElement("div")
    
    if (role === "user") {
      div.className = "flex justify-end"
      div.innerHTML = `
        <div class="max-w-[80%] px-4 py-2 rounded-lg bg-cyan-600 text-white text-sm">
          ${this.escapeHtml(text)}
        </div>
      `
    } else if (role === "assistant") {
      div.className = "flex justify-start"
      div.innerHTML = `
        <div class="max-w-[80%] px-4 py-2 rounded-lg bg-slate-700 text-slate-200 text-sm">
          ${this.formatMarkdown(text)}
        </div>
      `
    } else {
      // System messages
      div.className = "flex justify-center"
      div.innerHTML = `
        <div class="px-4 py-2 text-slate-500 text-sm italic">
          ${this.escapeHtml(text)}
        </div>
      `
    }

    this.messagesTarget.appendChild(div)
    this.scrollToBottom()
  }

  async createRequest(planContent) {
    // Validate we have the original input
    if (!this.originalInput) {
      console.error("Create request error: originalInput is missing")
      this.showError("Session expired. Please refresh the page and try again.")
      return
    }

    // Create the actual request with the plan
    try {
      const response = await fetch("/requests", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "X-CSRF-Token": this.csrfToken
        },
        body: JSON.stringify({
          request: { original_input: this.originalInput },
          plan_content: planContent,
          request_group_id: this.requestGroupIdValue || null
        })
      })

      const data = await response.json()

      if (data.success && data.redirect_url) {
        window.location.href = data.redirect_url
      } else if (data.success) {
        // Fallback: request was created but redirect URL missing
        window.location.href = "/requests"
      } else {
        this.showError(data.errors?.join(", ") || "Failed to create request.")
      }
    } catch (error) {
      console.error("Create request error:", error)
      this.showError("Failed to create request. Please try again.")
    }
  }

  showProcessing() {
    this.inputFormTarget.classList.add("hidden")
    this.processingAreaTarget.classList.remove("hidden")
    if (this.hasChatAreaTarget) {
      this.chatAreaTarget.classList.add("hidden")
    }
    this.startLoadingTextRotationWithDelay()
  }

  showChat() {
    this.stopLoadingTextRotation()
    this.inputFormTarget.classList.add("hidden")
    this.processingAreaTarget.classList.add("hidden")
    this.chatAreaTarget.classList.remove("hidden")

    // Reset textarea height -- auto-resize set it to 0px while the chat area was hidden
    this.chatInputTarget.style.height = "auto"
    this.chatInputTarget.focus()

    // Update the locked model label to show which model was selected at launch
    if (this.selectedModelName) {
      const lockedLabel = this.chatAreaTarget.querySelector("[data-locked-model-text]")
      if (lockedLabel) lockedLabel.textContent = this.selectedModelName
    }
  }

  showError(message) {
    this.stopLoadingTextRotation()
    alert(message)
    // Reset to input form
    this.processingAreaTarget.classList.add("hidden")
    if (this.hasChatAreaTarget) {
      this.chatAreaTarget.classList.add("hidden")
    }
    this.inputFormTarget.classList.remove("hidden")
  }

  // Start rotating fun loading messages after a 5-second delay
  startLoadingTextRotationWithDelay() {
    this.stopLoadingTextRotation()
    if (this.hasProcessingStatusTarget) {
      this.loadingTextDelayTimeout = setTimeout(() => {
        this.loadingTextRotator = createLoadingTextRotator(this.processingStatusTarget)
        this.loadingTextRotator.start()
      }, 5000)
    }
  }

  stopLoadingTextRotation() {
    if (this.loadingTextDelayTimeout) {
      clearTimeout(this.loadingTextDelayTimeout)
      this.loadingTextDelayTimeout = null
    }
    if (this.loadingTextRotator) {
      this.loadingTextRotator.stop()
      this.loadingTextRotator = null
    }
  }

  addThinkingIndicator() {
    this.removeThinkingIndicator()
    const div = document.createElement("div")
    div.id = "thinking-indicator"
    div.className = "flex justify-start"
    div.innerHTML = `
      <div class="max-w-[80%] px-4 py-2 rounded-lg bg-slate-700 text-slate-400 text-sm flex items-center gap-2">
        <span class="flex gap-1">
          <span class="w-1.5 h-1.5 bg-slate-400 rounded-full animate-bounce" style="animation-delay: 0ms"></span>
          <span class="w-1.5 h-1.5 bg-slate-400 rounded-full animate-bounce" style="animation-delay: 150ms"></span>
          <span class="w-1.5 h-1.5 bg-slate-400 rounded-full animate-bounce" style="animation-delay: 300ms"></span>
        </span>
        Thinking...
      </div>
    `
    this.messagesTarget.appendChild(div)
    this.scrollToBottom()
  }

  removeThinkingIndicator() {
    const indicator = document.getElementById("thinking-indicator")
    if (indicator) indicator.remove()
  }

  scrollToBottom() {
    if (this.hasMessagesTarget) {
      this.messagesTarget.scrollTop = this.messagesTarget.scrollHeight
    }
  }

  escapeHtml(text) {
    const div = document.createElement("div")
    div.textContent = text
    return div.innerHTML
  }

  formatMarkdown(text) {
    // Basic markdown formatting - escape HTML first, then apply markdown
    let html = this.escapeHtml(text)
    
    // Convert code blocks
    html = html.replace(/```(\w*)\n?([\s\S]*?)```/g, '<pre class="bg-slate-800 p-2 rounded mt-2 overflow-x-auto"><code>$2</code></pre>')
    
    // Convert inline code
    html = html.replace(/`([^`]+)`/g, '<code class="bg-slate-800 px-1 rounded">$1</code>')
    
    // Convert bold
    html = html.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
    
    // Convert line breaks
    html = html.replace(/\n/g, '<br>')
    
    return html
  }

  // Collect image files from the image-upload controller nested inside this element.
  // We read from the controller's internal files array (not the input element)
  // because image-upload resets the input after each selection to allow re-picks.
  getSelectedImageFiles() {
    const uploadEl = this.element.querySelector('[data-controller="image-upload"]')
    if (!uploadEl) return []

    const uploadController = this.application.getControllerForElementAndIdentifier(uploadEl, "image-upload")
    return uploadController?.files || []
  }

  get csrfToken() {
    const meta = document.querySelector('meta[name="csrf-token"]')
    return meta ? meta.content : ""
  }
}
