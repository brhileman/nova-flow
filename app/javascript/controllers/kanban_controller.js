import { Controller } from "@hotwired/stimulus"
import Sortable from "sortablejs"

// Manages the kanban board: cross-column drag-and-drop for request cards
export default class extends Controller {
  static targets = ["column", "cardList"]
  static values = {
    projectId: String
  }

  initialize() {
    this.sortables = []
  }

  connect() {
    this.cardListTargets.forEach(list => {
      this.initializeSortableForList(list)
    })
  }

  disconnect() {
    this.sortables.forEach(s => s.destroy())
    this.sortables = []
  }

  cardListTargetConnected(element) {
    this.initializeSortableForList(element)
  }

  initializeSortableForList(list) {
    // Avoid duplicate initialization
    if (list.dataset.sortableInitialized) return

    const sortable = new Sortable(list, {
      group: "kanban",
      animation: 150,
      draggable: ".kanban-card",
      ghostClass: "kanban-ghost",
      dragClass: "kanban-drag",
      chosenClass: "kanban-chosen",
      delay: 100,
      delayOnTouchOnly: true,
      onEnd: this.onEnd.bind(this)
    })

    list.dataset.sortableInitialized = "true"
    this.sortables.push(sortable)
  }

  async onEnd(event) {
    const { item, from, to } = event
    const requestId = item.dataset.requestId
    const newGroupId = to.dataset.groupId

    if (!requestId) {
      console.error("[Kanban] No request ID found on dragged item")
      return
    }

    // Gather sibling IDs in the target column (new order)
    const siblingCards = to.querySelectorAll("[data-request-id]")
    const siblingIds = Array.from(siblingCards).map(card => card.dataset.requestId)

    const csrfToken = document.querySelector("[name='csrf-token']")?.content

    try {
      const response = await fetch(`/requests/${requestId}/move`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "X-CSRF-Token": csrfToken,
          "X-Requested-With": "XMLHttpRequest"
        },
        body: JSON.stringify({
          request_group_id: newGroupId || null,
          sibling_ids: siblingIds
        })
      })

      if (!response.ok) {
        const text = await response.text()
        console.error("[Kanban] Failed to move request:", response.status, text)
      }

      // Update column counts
      this.updateColumnCounts()
    } catch (error) {
      console.error("[Kanban] Error moving request:", error)
    }
  }

  updateColumnCounts() {
    this.columnTargets.forEach(column => {
      const cardList = column.querySelector("[data-kanban-target='cardList']")
      const countBadge = column.querySelector("[data-kanban-count]")
      if (cardList && countBadge) {
        const count = cardList.querySelectorAll("[data-request-id]").length
        countBadge.textContent = count
      }
    })
  }
}
