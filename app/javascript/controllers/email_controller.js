import { Controller } from "@hotwired/stimulus"

// Puts the email address together in the browser, so it isn't in the HTML for
// scrapers. Headless Chrome runs this too, so the CV PDF has the plain address.
export default class extends Controller {
  static values = { user: String, domain: String }

  connect() {
    const address = `${this.userValue}@${this.domainValue}`
    this.element.href = `mailto:${address}`
    this.element.textContent = address
  }
}
