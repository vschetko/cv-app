import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["list", "template", "row", "position", "destroy"]
  static values = { placeholder: { type: String, default: "NEW_ROW" } }

  connect() {
    this.rowTargets.filter((row) => row.hidden).forEach((row) => this.disableFields(row))
    this.renumber()
  }

  add() {
    const html = this.templateTarget.innerHTML.replaceAll(this.placeholderValue, `${Date.now()}`)
    this.listTarget.insertAdjacentHTML("beforeend", html)
    this.renumber()
    this.visibleRows.at(-1)?.querySelector("input:not([type=hidden]), textarea, select")?.focus()
  }

  remove(event) {
    const row = this.rowFor(event)
    const destroy = this.destroyTargets.find((field) => row.contains(field))
    if (row.querySelector("input[name$='[id]']") && destroy) {
      destroy.value = "1"
      this.disableFields(row)
      row.hidden = true
    } else {
      row.remove()
    }
    this.renumber()
  }

  moveUp(event) {
    const row = this.rowFor(event)
    const previous = this.visibleRows[this.visibleRows.indexOf(row) - 1]
    if (previous) previous.before(row)
    this.afterMove(event)
  }

  moveDown(event) {
    const row = this.rowFor(event)
    const next = this.visibleRows[this.visibleRows.indexOf(row) + 1]
    if (next) next.after(row)
    this.afterMove(event)
  }

  afterMove(event) {
    this.renumber()
    event.currentTarget.focus()
  }

  renumber() {
    this.visibleRows.forEach((row, index) => {
      const position = this.positionTargets.find((field) => row.contains(field))
      if (position) position.value = index
    })
  }

  disableFields(row) {
    row.querySelectorAll("input:not([type=hidden]), textarea, select").forEach((field) => { field.disabled = true })
  }

  rowFor(event) {
    return this.rowTargets.find((row) => row.contains(event.currentTarget))
  }

  get visibleRows() {
    return this.rowTargets.filter((row) => !row.hidden && this.listTarget.contains(row))
  }
}
