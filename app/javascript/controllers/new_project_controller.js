import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["emailInput", "emailList", "emailHiddenFields"]

  connect() {
    this.emails = []
  }

  addEmail(event) {
    event.preventDefault()
    const input = this.emailInputTarget
    const email = input.value.trim().toLowerCase()

    if (!email) return
    if (!email.endsWith("@launchpadlab.com")) {
      input.setCustomValidity("Only @launchpadlab.com emails can be added.")
      input.reportValidity()
      return
    }
    if (this.emails.includes(email)) {
      input.setCustomValidity("This email has already been added.")
      input.reportValidity()
      return
    }

    input.setCustomValidity("")
    this.emails.push(email)
    input.value = ""
    this.renderEmails()
  }

  removeEmail(event) {
    const email = event.currentTarget.dataset.email
    this.emails = this.emails.filter(e => e !== email)
    this.renderEmails()
  }

  renderEmails() {
    // Render pills
    this.emailListTarget.innerHTML = this.emails.map(email => `
      <span class="inline-flex items-center gap-1.5 rounded-full bg-slate-700 border border-slate-600 px-3 py-1 text-xs text-slate-200">
        ${email}
        <button type="button" data-action="new-project#removeEmail" data-email="${email}" class="text-slate-400 hover:text-white cursor-pointer">
          <svg class="h-3 w-3" fill="none" viewBox="0 0 24 24" stroke="currentColor"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" /></svg>
        </button>
      </span>
    `).join("")

    // Render hidden fields
    this.emailHiddenFieldsTarget.innerHTML = this.emails.map(email =>
      `<input type="hidden" name="collaborator_emails[]" value="${email}" />`
    ).join("")
  }

}
