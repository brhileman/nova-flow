import { Controller } from "@hotwired/stimulus"

// Auto-save controller for Design Guidance
// Handles debounced specs save, immediate image uploads, and figma link saves.
//
// Mirrors the plan_editor_controller auto-save pattern.
export default class extends Controller {
  static targets = ["specs", "existingImages"]

  static values = {
    autosaveUrl: String,     // PATCH endpoint for specs + figma links
    uploadUrl: String,       // POST endpoint for images
    statusId: String         // ID of the external status element
  }

  connect() {
    this.saveTimeout = null
    this.pendingSave = false
    this.retryCount = 0
    this.maxRetries = 3
    this.lastSavedSpecs = this.hasSpecsTarget ? this.specsTarget.value : ""

    // Store bound references for proper cleanup
    this.boundHandleImagesAdded = this.handleImagesAdded.bind(this)
    this.boundHandleFigmaLinksChanged = this.handleFigmaLinksChanged.bind(this)
    this.boundBeforeUnload = this.beforeUnload.bind(this)

    // Listen for image-upload dispatched events (files added)
    this.element.addEventListener("image-upload:filesAdded", this.boundHandleImagesAdded)

    // Listen for figma-links dispatched events (links changed)
    this.element.addEventListener("figma-links:changed", this.boundHandleFigmaLinksChanged)

    // Unsaved changes warning
    window.addEventListener("beforeunload", this.boundBeforeUnload)
  }

  disconnect() {
    this.stopSaveTimeout()
    window.removeEventListener("beforeunload", this.boundBeforeUnload)
    this.element.removeEventListener("image-upload:filesAdded", this.boundHandleImagesAdded)
    this.element.removeEventListener("figma-links:changed", this.boundHandleFigmaLinksChanged)
  }

  // ============ SPECS AUTO-SAVE (debounced) ============

  specsChanged() {
    if (!this.hasSpecsTarget) return
    if (this.specsTarget.value === this.lastSavedSpecs) return

    this.stopSaveTimeout()
    this.saveTimeout = setTimeout(() => this.saveSpecs(), 800)
    this.showStatus("Unsaved changes...", "warning")
  }

  async saveSpecs() {
    if (!this.hasSpecsTarget || !this.autosaveUrlValue) return

    const content = this.specsTarget.value
    if (content === this.lastSavedSpecs) return

    this.pendingSave = true
    this.showStatus("Saving...", "info")

    try {
      await this.saveWithRetry(this.autosaveUrlValue, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": this.csrfToken
        },
        body: JSON.stringify({ specifications: content })
      })

      this.lastSavedSpecs = content
      this.pendingSave = false
      this.retryCount = 0
      this.showStatus("Saved", "success")
      this.clearStatusAfterDelay()
    } catch (error) {
      this.pendingSave = false
      this.showStatus("Save failed. Click to retry.", "error")
      console.error("[DesignGuidance] Specs save error:", error)
    }
  }

  // ============ IMAGE AUTO-UPLOAD (immediate) ============

  handleImagesAdded(event) {
    const files = event.detail?.files
    if (!files || files.length === 0) return
    this.uploadImages(files)
  }

  async uploadImages(files) {
    if (!this.uploadUrlValue) return

    this.showStatus("Uploading images...", "info")

    const formData = new FormData()
    files.forEach(file => formData.append("images[]", file))

    try {
      const response = await fetch(this.uploadUrlValue, {
        method: "POST",
        headers: {
          "X-CSRF-Token": this.csrfToken
        },
        body: formData
      })

      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      const data = await response.json()
      if (data.success) {
        // Append newly uploaded images to the existing images grid
        this.appendUploadedImages(data.images)
        // Clear the pending files from the image-upload controller
        this.clearPendingFiles()
        this.showStatus("Images saved", "success")
        this.clearStatusAfterDelay()
      } else {
        throw new Error(data.error || "Upload failed")
      }
    } catch (error) {
      this.showStatus("Image upload failed", "error")
      console.error("[DesignGuidance] Image upload error:", error)
    }
  }

  appendUploadedImages(images) {
    if (!this.hasExistingImagesTarget || !images?.length) return

    // Make the grid visible if it was hidden
    this.existingImagesTarget.classList.remove("hidden")

    images.forEach(img => {
      const wrapper = document.createElement("div")
      wrapper.className = "relative group"

      const imgEl = document.createElement("img")
      imgEl.src = img.url
      imgEl.alt = img.filename
      imgEl.className = "w-full h-28 object-cover rounded-lg border border-slate-700"

      const overlay = document.createElement("div")
      overlay.className = "absolute inset-0 bg-black/50 opacity-0 group-hover:opacity-100 transition-opacity rounded-lg flex items-center justify-center"
      overlay.innerHTML = '<span class="text-xs text-white bg-slate-900/80 rounded px-2 py-1">Saved</span>'

      wrapper.appendChild(imgEl)
      wrapper.appendChild(overlay)
      this.existingImagesTarget.appendChild(wrapper)
    })
  }

  clearPendingFiles() {
    // Find the image-upload controller within this element and reset it
    const imageUploadEl = this.element.querySelector('[data-controller~="image-upload"]')
    if (!imageUploadEl) return

    const imageUploadController = this.application.getControllerForElementAndIdentifier(imageUploadEl, "image-upload")
    if (imageUploadController) {
      imageUploadController.files = []
      imageUploadController.syncFilesToInput()
      imageUploadController.updateUI()
    }
  }

  // ============ FIGMA LINKS AUTO-SAVE ============

  handleFigmaLinksChanged() {
    this.stopSaveTimeout()
    this.saveTimeout = setTimeout(() => this.saveFigmaLinks(), 600)
    this.showStatus("Unsaved changes...", "warning")
  }

  // Called on blur/input of figma link fields for debounced save
  figmaLinkChanged() {
    this.stopSaveTimeout()
    this.saveTimeout = setTimeout(() => this.saveFigmaLinks(), 800)
    this.showStatus("Unsaved changes...", "warning")
  }

  async saveFigmaLinks() {
    if (!this.autosaveUrlValue) return

    const links = this.collectFigmaLinks()
    this.pendingSave = true
    this.showStatus("Saving...", "info")

    try {
      await this.saveWithRetry(this.autosaveUrlValue, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": this.csrfToken
        },
        body: JSON.stringify({ figma_links: links })
      })

      this.pendingSave = false
      this.retryCount = 0
      this.showStatus("Saved", "success")
      this.clearStatusAfterDelay()
    } catch (error) {
      this.pendingSave = false
      this.showStatus("Save failed. Click to retry.", "error")
      console.error("[DesignGuidance] Figma links save error:", error)
    }
  }

  collectFigmaLinks() {
    const rows = this.element.querySelectorAll('[data-figma-links-target="row"]')
    const links = []

    rows.forEach(row => {
      // Skip hidden (destroyed) rows
      if (row.classList.contains("hidden")) {
        const idInput = row.querySelector('input[name*="[id]"]')
        if (idInput?.value) {
          links.push({ id: idInput.value, _destroy: "1" })
        }
        return
      }

      const urlInput = row.querySelector('input[name*="[url]"]')
      const descInput = row.querySelector('input[name*="[description]"]')
      const idInput = row.querySelector('input[name*="[id]"]')
      const positionInput = row.querySelector('input[name*="[position]"]')

      if (urlInput?.value?.trim()) {
        links.push({
          id: idInput?.value || null,
          url: urlInput.value.trim(),
          description: descInput?.value?.trim() || "",
          position: positionInput?.value || links.length
        })
      }
    })

    return links
  }

  // ============ SHARED HELPERS ============

  async saveWithRetry(url, options) {
    let lastError = null

    for (let attempt = 0; attempt < this.maxRetries; attempt++) {
      try {
        const response = await fetch(url, options)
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

  retryStatus() {
    if (this.hasSpecsTarget && this.specsTarget.value !== this.lastSavedSpecs) {
      this.saveSpecs()
    } else {
      this.saveFigmaLinks()
    }
  }

  beforeUnload(event) {
    const hasUnsavedSpecs = this.hasSpecsTarget && this.specsTarget.value !== this.lastSavedSpecs
    if (this.pendingSave || hasUnsavedSpecs) {
      event.preventDefault()
      event.returnValue = "You have unsaved changes."
      return event.returnValue
    }
  }

  get statusElement() {
    if (this.statusIdValue) {
      return document.getElementById(this.statusIdValue)
    }
    return null
  }

  showStatus(message, type = "info") {
    const el = this.statusElement
    if (!el) return

    const colors = {
      info: "text-slate-400",
      success: "text-emerald-400",
      warning: "text-amber-400",
      error: "text-red-400 cursor-pointer hover:underline"
    }

    el.textContent = message
    el.className = `text-xs transition-opacity ${colors[type] || colors.info}`

    if (type === "error") {
      el.setAttribute("data-action", "click->design-guidance#retryStatus")
    } else {
      el.removeAttribute("data-action")
    }
  }

  clearStatusAfterDelay() {
    setTimeout(() => {
      if (!this.pendingSave) {
        this.clearStatus()
      }
    }, 3000)
  }

  clearStatus() {
    const el = this.statusElement
    if (el) el.textContent = ""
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

  get csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content || ""
  }
}
