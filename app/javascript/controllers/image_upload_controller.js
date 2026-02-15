import { Controller } from "@hotwired/stimulus"

// Multi-file image upload controller with drag-and-drop, previews, and file management
//
// Usage:
//   data-controller="image-upload"
//   data-image-upload-target="dropzone"       - the drop zone area
//   data-image-upload-target="input"          - the file input element
//   data-image-upload-target="previews"       - container for image previews
//   data-image-upload-target="emptyState"     - full prompt shown when no files selected
//   data-image-upload-target="addMoreButton"  - compact "Add more" button shown when files exist
//   data-image-upload-target="counter"        - file count display
//
export default class extends Controller {
  static targets = ["dropzone", "input", "previews", "emptyState", "addMoreButton", "counter"]

  connect() {
    this.files = [] // Accumulated files array
    this.updateUI()
  }

  // ----- Drag & Drop -----

  dragOver(event) {
    event.preventDefault()
    event.stopPropagation()
    this.dropzoneTarget.classList.add("border-cyan-500", "bg-cyan-500/5")
    this.dropzoneTarget.classList.remove("border-slate-600")
  }

  dragLeave(event) {
    event.preventDefault()
    event.stopPropagation()
    this.dropzoneTarget.classList.remove("border-cyan-500", "bg-cyan-500/5")
    this.dropzoneTarget.classList.add("border-slate-600")
  }

  drop(event) {
    event.preventDefault()
    event.stopPropagation()
    this.dropzoneTarget.classList.remove("border-cyan-500", "bg-cyan-500/5")
    this.dropzoneTarget.classList.add("border-slate-600")

    const droppedFiles = Array.from(event.dataTransfer.files).filter(file =>
      file.type.startsWith("image/")
    )

    if (droppedFiles.length > 0) {
      this.addFiles(droppedFiles)
    }
  }

  // ----- File Input -----

  selectFiles(event) {
    const selectedFiles = Array.from(event.target.files)
    if (selectedFiles.length > 0) {
      this.addFiles(selectedFiles)
    }
    // Reset the input so the same file(s) can be re-selected if removed
    event.target.value = ""
  }

  // Trigger the hidden file input via the "Upload files" link/button
  triggerInput(event) {
    event.preventDefault()
    this.inputTarget.click()
  }

  // ----- File Management -----

  addFiles(newFiles) {
    // Filter out duplicates by name+size+lastModified
    const existingKeys = new Set(
      this.files.map(f => `${f.name}-${f.size}-${f.lastModified}`)
    )

    const uniqueNewFiles = newFiles.filter(
      f => !existingKeys.has(`${f.name}-${f.size}-${f.lastModified}`)
    )

    this.files.push(...uniqueNewFiles)
    this.syncFilesToInput()
    this.updateUI()

    // Dispatch event for auto-save (design-guidance controller listens for this)
    if (uniqueNewFiles.length > 0) {
      this.dispatch("filesAdded", { detail: { files: uniqueNewFiles } })
    }
  }

  removeFile(event) {
    event.preventDefault()
    const index = parseInt(event.currentTarget.dataset.index, 10)
    this.files.splice(index, 1)
    this.syncFilesToInput()
    this.updateUI()
  }

  // ----- Sync to Form -----

  syncFilesToInput() {
    // Use DataTransfer to create a new FileList from our accumulated files
    const dataTransfer = new DataTransfer()
    this.files.forEach(file => dataTransfer.items.add(file))
    this.inputTarget.files = dataTransfer.files
  }

  // ----- UI Updates -----

  updateUI() {
    this.renderPreviews()
    this.toggleStates()
    this.updateCounter()
  }

  renderPreviews() {
    if (!this.hasPreviewsTarget) return
    this.previewsTarget.innerHTML = ""

    if (this.files.length === 0) return

    this.files.forEach((file, index) => {
      const wrapper = document.createElement("div")
      wrapper.className = "relative group"

      const img = document.createElement("img")
      img.className = "w-full h-28 object-cover rounded-lg border border-slate-600"
      img.src = URL.createObjectURL(file)
      img.alt = file.name
      img.onload = () => URL.revokeObjectURL(img.src)

      const overlay = document.createElement("div")
      overlay.className = "absolute inset-0 bg-black/50 opacity-0 group-hover:opacity-100 transition-opacity rounded-lg flex flex-col items-center justify-center gap-1"

      const fileName = document.createElement("span")
      fileName.className = "text-xs text-white truncate max-w-[90%] px-1"
      fileName.textContent = file.name

      const removeBtn = document.createElement("button")
      removeBtn.type = "button"
      removeBtn.className = "flex items-center gap-1 text-xs text-red-400 hover:text-red-300 transition-colors bg-slate-900/80 rounded px-2 py-1"
      removeBtn.dataset.index = index
      removeBtn.dataset.action = "click->image-upload#removeFile"
      removeBtn.innerHTML = `
        <svg class="w-3.5 h-3.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16" />
        </svg>
        Remove
      `

      overlay.appendChild(fileName)
      overlay.appendChild(removeBtn)
      wrapper.appendChild(img)
      wrapper.appendChild(overlay)
      this.previewsTarget.appendChild(wrapper)
    })
  }

  toggleStates() {
    const hasFiles = this.files.length > 0

    // Show the full empty-state prompt when no files, hide when files exist
    if (this.hasEmptyStateTarget) {
      this.emptyStateTarget.classList.toggle("hidden", hasFiles)
    }

    // Show the compact "Add more" button when files exist, hide when empty
    if (this.hasAddMoreButtonTarget) {
      this.addMoreButtonTarget.classList.toggle("hidden", !hasFiles)
    }
  }

  updateCounter() {
    if (!this.hasCounterTarget) return
    if (this.files.length > 0) {
      this.counterTarget.textContent = `${this.files.length} file${this.files.length === 1 ? "" : "s"} selected`
      this.counterTarget.classList.remove("hidden")
    } else {
      this.counterTarget.textContent = ""
      this.counterTarget.classList.add("hidden")
    }
  }
}
