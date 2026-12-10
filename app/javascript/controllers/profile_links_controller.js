import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["list", "template", "link", "position", "destroy"]

  connect() {
    this.renumber()
  }

  add() {
    const html = this.templateTarget.innerHTML.replace(/NEW_LINK/g, `${Date.now()}`)
    this.listTarget.insertAdjacentHTML("beforeend", html)
    this.renumber()
    this.visibleLinks.at(-1).querySelector("input:not([type=hidden])").focus()
  }

  remove(event) {
    const link = this.linkFor(event)
    const id = link.querySelector("input[name$='[id]']")
    if (id) {
      link.querySelector("[data-profile-links-target=destroy]").value = "1"
      link.querySelectorAll("input:not([type=hidden]), select").forEach((field) => { field.disabled = true })
      link.hidden = true
    } else {
      link.remove()
    }
    this.renumber()
  }

  moveUp(event) {
    const link = this.linkFor(event)
    const previous = this.visibleLinks[this.visibleLinks.indexOf(link) - 1]
    if (previous) previous.before(link)
    this.afterMove(event)
  }

  moveDown(event) {
    const link = this.linkFor(event)
    const next = this.visibleLinks[this.visibleLinks.indexOf(link) + 1]
    if (next) next.after(link)
    this.afterMove(event)
  }

  afterMove(event) {
    this.renumber()
    event.currentTarget.focus()
  }

  renumber() {
    this.visibleLinks.forEach((link, index) => {
      link.querySelector("[data-profile-links-target=position]").value = index
    })
  }

  linkFor(event) {
    return event.currentTarget.closest("[data-profile-links-target=link]")
  }

  get visibleLinks() {
    return this.linkTargets.filter((link) => !link.hidden && this.listTarget.contains(link))
  }
}
