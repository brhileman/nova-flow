import { Controller } from "@hotwired/stimulus"

// Technical Plan controller
// Handles: generate form submission, polling during generation, 
// edit/preview toggle, auto-save, and follow-up messages
export default class extends Controller {
  static targets = [
    // Empty state
    "form", "loading", "input", "submitBtn", "btnText", "spinner", "loadingText",
    // Ready state - editor
    "textarea", "status", "editMode", "previewMode", "previewContent", "editBtn", "previewBtn",
    // Follow-up input (used in ready + needs_clarification states)
    "followupInput"
  ]

  static values = {
    requestId: Number,
    generateUrl: String,
    updateUrl: String,
    followupUrl: String,
    pollUrl: String,
    pollingActive: { type: Boolean, default: false },
    lastSaved: String
  }

  connect() {
    // Auto-save state
    this.saveTimeout = null
    this.pendingSave = false
    this.retryCount = 0
    this.maxRetries = 3
    this.isPreviewMode = true

    // Initialize last saved content
    if (this.hasTextareaTarget) {
      this.lastSavedValue = this.textareaTarget.value
    }

    // Start polling if active
    if (this.pollingActiveValue) {
      this.startPolling()
    }

    // Unsaved changes warning
    this.boundBeforeUnload = this.beforeUnload.bind(this)
    window.addEventListener("beforeunload", this.boundBeforeUnload)
  }

  disconnect() {
    this.stopPolling()
    this.stopSaveTimeout()
    window.removeEventListener("beforeunload", this.boundBeforeUnload)
  }

  // ============ GENERATE (Empty State) ============

  async generate() {
    if (!this.hasInputTarget) return

    const prompt = this.inputTarget.value.trim()

    // Show loading on button
    if (this.hasSubmitBtnTarget) {
      this.submitBtnTarget.disabled = true
      this.submitBtnTarget.classList.add("opacity-75", "cursor-wait")
    }
    if (this.hasBtnTextTarget) {
      this.btnTextTarget.textContent = "Starting..."
    }
    if (this.hasSpinnerTarget) {
      this.spinnerTarget.classList.remove("hidden")
    }

    // After brief delay, show full loading state
    setTimeout(() => {
      if (this.hasFormTarget && this.hasLoadingTarget) {
        this.formTarget.classList.add("hidden")
        this.loadingTarget.classList.remove("hidden")
      }
    }, 300)

    // Read selected model from the model-selector hidden input (if present)
    const modelInput = this.element.querySelector('input[name="model"]')
    const model = modelInput ? modelInput.value : ""

    try {
      const params = { original_prompt: prompt }
      if (model) params.model = model

      const response = await fetch(this.generateUrlValue, {
        method: "POST",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
          "Accept": "text/vnd.turbo-stream.html",
          "X-CSRF-Token": this.csrfToken
        },
        body: new URLSearchParams(params)
      })

      if (response.ok) {
        const html = await response.text()
        Turbo.renderStreamMessage(html)
      } else {
        this.resetGenerateForm("Failed to start. Try again.")
      }
    } catch (error) {
      console.error("[TechnicalPlan] Generate error:", error)
      this.resetGenerateForm("Connection error. Try again.")
    }
  }

  resetGenerateForm(message) {
    if (this.hasFormTarget) this.formTarget.classList.remove("hidden")
    if (this.hasLoadingTarget) this.loadingTarget.classList.add("hidden")
    if (this.hasSubmitBtnTarget) {
      this.submitBtnTarget.disabled = false
      this.submitBtnTarget.classList.remove("opacity-75", "cursor-wait")
    }
    if (this.hasBtnTextTarget) this.btnTextTarget.textContent = "Generate Technical Plan"
    if (this.hasSpinnerTarget) this.spinnerTarget.classList.add("hidden")
  }

  // ============ POLLING (Generating State) ============

  startPolling() {
    if (this.polling || !this.pollUrlValue) return
    console.log(`[TechnicalPlan] Starting polling`)
    this.poll()
    this.polling = setInterval(() => this.poll(), 2000)
  }

  stopPolling() {
    if (this.polling) {
      console.log(`[TechnicalPlan] Stopping polling`)
      clearInterval(this.polling)
      this.polling = null
    }
  }

  async poll() {
    if (!this.pollUrlValue) return

    try {
      const response = await fetch(this.pollUrlValue, {
        headers: {
          "Accept": "text/vnd.turbo-stream.html",
          "X-Requested-With": "XMLHttpRequest"
        }
      })

      if (response.ok) {
        const html = await response.text()
        Turbo.renderStreamMessage(html)
        // The turbo stream will replace the panel, which may disconnect this controller
        // and reconnect a new one (in ready/needs_clarification state) that won't poll
      }
    } catch (error) {
      console.error("[TechnicalPlan] Polling error:", error)
    }
  }

  // ============ EDIT/PREVIEW TOGGLE (Ready State) ============

  showPreview() {
    if (this.isPreviewMode) return
    this.isPreviewMode = true

    if (this.hasPreviewContentTarget && this.hasTextareaTarget) {
      const content = this.textareaTarget.value
      if (content) {
        this.previewContentTarget.innerHTML = this.renderMarkdown(content)
      } else {
        this.previewContentTarget.innerHTML = '<p class="text-slate-500 italic">No technical plan content yet.</p>'
      }
    }

    if (this.hasEditModeTarget) this.editModeTarget.classList.add("hidden")
    if (this.hasPreviewModeTarget) this.previewModeTarget.classList.remove("hidden")
    this.updateToggleButtons()
  }

  showEdit() {
    if (!this.isPreviewMode) return
    this.isPreviewMode = false

    if (this.hasPreviewModeTarget) this.previewModeTarget.classList.add("hidden")
    if (this.hasEditModeTarget) this.editModeTarget.classList.remove("hidden")
    this.updateToggleButtons()

    if (this.hasTextareaTarget) this.textareaTarget.focus()
  }

  updateToggleButtons() {
    const activeClass = "bg-slate-700 text-white"
    const inactiveClass = "text-slate-400 hover:text-white"

    if (this.hasEditBtnTarget) {
      this.editBtnTarget.className = `px-3 py-1 text-xs font-medium rounded transition-colors ${this.isPreviewMode ? inactiveClass : activeClass}`
    }
    if (this.hasPreviewBtnTarget) {
      this.previewBtnTarget.className = `px-3 py-1 text-xs font-medium rounded transition-colors ${this.isPreviewMode ? activeClass : inactiveClass}`
    }
  }

  // ============ AUTO-SAVE (Ready State) ============

  contentChanged() {
    if (!this.hasTextareaTarget) return
    if (this.textareaTarget.value === this.lastSavedValue) return

    this.stopSaveTimeout()
    this.saveTimeout = setTimeout(() => this.save(), 800)
    this.showStatus("Unsaved changes...", "warning")
  }

  async save() {
    if (!this.hasTextareaTarget || !this.updateUrlValue) return

    const content = this.textareaTarget.value
    if (content === this.lastSavedValue) return

    this.pendingSave = true
    this.showStatus("Saving...", "info")

    try {
      await this.saveWithRetry(content)
      this.lastSavedValue = content
      this.pendingSave = false
      this.retryCount = 0
      this.showStatus("Saved", "success")

      setTimeout(() => {
        if (!this.pendingSave && !this.hasUnsavedChanges()) {
          this.clearStatus()
        }
      }, 3000)
    } catch (error) {
      this.pendingSave = false
      this.showStatus("Save failed. Click to retry.", "error")
    }
  }

  async saveWithRetry(content) {
    let lastError = null

    for (let attempt = 0; attempt < this.maxRetries; attempt++) {
      try {
        const response = await fetch(this.updateUrlValue, {
          method: "PATCH",
          headers: {
            "Content-Type": "application/json",
            "X-CSRF-Token": this.csrfToken
          },
          body: JSON.stringify({ plan_content: content })
        })

        if (!response.ok) throw new Error(`HTTP ${response.status}`)

        const data = await response.json()
        if (data.success) return data
        throw new Error(data.error || "Save failed")
      } catch (error) {
        lastError = error
        this.retryCount++
        if (attempt < this.maxRetries - 1) {
          const delay = Math.pow(2, attempt) * 1000
          this.showStatus(`Save failed, retrying... (${attempt + 1}/${this.maxRetries})`, "warning")
          await this.sleep(delay)
        }
      }
    }

    throw lastError
  }

  // ============ FOLLOW-UP MESSAGES ============

  async sendFollowup(event) {
    // Allow Shift+Enter for newlines in textarea
    if (event && event.type === "keydown" && event.shiftKey) return
    if (event) event.preventDefault()

    if (!this.hasFollowupInputTarget || !this.followupUrlValue) return

    const message = this.followupInputTarget.value.trim()
    if (!message) return

    this.followupInputTarget.value = ""
    this.followupInputTarget.style.height = "auto"
    this.followupInputTarget.disabled = true

    try {
      const response = await fetch(this.followupUrlValue, {
        method: "POST",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
          "Accept": "text/vnd.turbo-stream.html",
          "X-CSRF-Token": this.csrfToken
        },
        body: new URLSearchParams({ message: message })
      })

      if (response.ok) {
        const html = await response.text()
        Turbo.renderStreamMessage(html)
      } else {
        this.followupInputTarget.value = message
        this.followupInputTarget.disabled = false
      }
    } catch (error) {
      console.error("[TechnicalPlan] Followup error:", error)
      this.followupInputTarget.value = message
      this.followupInputTarget.disabled = false
    }
  }

  // ============ HELPERS ============

  showStatus(message, type = "info") {
    if (!this.hasStatusTarget) return

    const colors = {
      info: "text-slate-400",
      success: "text-emerald-400",
      warning: "text-amber-400",
      error: "text-red-400 cursor-pointer hover:underline"
    }

    this.statusTarget.textContent = message
    this.statusTarget.className = `text-xs ${colors[type] || colors.info}`
  }

  clearStatus() {
    if (this.hasStatusTarget) this.statusTarget.textContent = ""
  }

  hasUnsavedChanges() {
    if (!this.hasTextareaTarget) return false
    return this.textareaTarget.value !== this.lastSavedValue
  }

  beforeUnload(event) {
    if (this.pendingSave || this.hasUnsavedChanges()) {
      event.preventDefault()
      event.returnValue = "You have unsaved changes."
      return event.returnValue
    }
  }

  stopSaveTimeout() {
    if (this.saveTimeout) {
      clearTimeout(this.saveTimeout)
      this.saveTimeout = null
    }
  }

  sleep(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  // Simple client-side markdown rendering for preview
  renderMarkdown(text) {
    if (!text) return ""

    return text
      .replace(/^### (.+)$/gm, '<h3 class="text-base font-semibold text-slate-200 mt-4 mb-2">$1</h3>')
      .replace(/^## (.+)$/gm, '<h2 class="text-lg font-semibold text-slate-100 mt-6 mb-3 border-b border-slate-700 pb-2">$1</h2>')
      .replace(/^# (.+)$/gm, '<h1 class="text-xl font-bold text-white mt-6 mb-4">$1</h1>')
      .replace(/\*\*([^*]+)\*\*/g, '<strong class="font-semibold text-slate-100">$1</strong>')
      .replace(/\*([^*]+)\*/g, '<em>$1</em>')
      .replace(/```([^`]+)```/gs, '<pre class="bg-slate-900 p-3 rounded-md text-sm overflow-x-auto my-3 text-slate-300"><code>$1</code></pre>')
      .replace(/`([^`]+)`/g, '<code class="bg-slate-900 px-1.5 py-0.5 rounded text-sm text-cyan-400">$1</code>')
      .replace(/^- \[ \] (.+)$/gm, '<div class="flex items-start gap-2 my-1"><span class="text-slate-500">☐</span><span>$1</span></div>')
      .replace(/^- \[x\] (.+)$/gim, '<div class="flex items-start gap-2 my-1"><span class="text-emerald-400">☑</span><span class="line-through text-slate-500">$1</span></div>')
      .replace(/^- (.+)$/gm, '<li class="ml-4 my-1">$1</li>')
      .replace(/^(\d+)\. (.+)$/gm, '<li class="ml-4 my-1"><span class="text-slate-400 mr-2">$1.</span>$2</li>')
      .replace(/^---$/gm, '<hr class="border-slate-700 my-4">')
      .replace(/\n\n/g, '</p><p class="my-2 text-slate-300">')
      .replace(/\n/g, '<br>')
      .replace(/^/, '<p class="my-2 text-slate-300">')
      .replace(/$/, '</p>')
  }

  get csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content || ""
  }
}
