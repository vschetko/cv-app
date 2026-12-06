import { Controller } from "@hotwired/stimulus"

// Skill and language chips are plain text in the HTML, so parsers and reader
// modes (which drop buttons) keep them. Here they become toggle buttons: a
// press, or Enter or Space, marks a chip green, another one unmarks it. Each
// press plays a short "pushed in" animation (.is-pressed).
//
// The keyboard reaches each list of chips (a skill group, the languages) with
// one Tab stop, not one per chip: the arrow keys move between the chips of a
// list, Home and End go to its first and last. The list remembers the chip
// last used, so Tab comes back to it (a "roving tabindex").
export default class extends Controller {
  static targets = ["chip"]

  chipTargetConnected(chip) {
    chip.setAttribute("role", "button")
    chip.setAttribute("aria-pressed", "false")
    chip.setAttribute("tabindex", this.chipsOf(chip)[0] === chip ? "0" : "-1")
    chip.addEventListener("click", this.toggle)
    chip.addEventListener("keydown", this.onKeydown)
  }

  chipTargetDisconnected(chip) {
    chip.removeEventListener("click", this.toggle)
    chip.removeEventListener("keydown", this.onKeydown)
  }

  onKeydown = (event) => {
    const chip = event.currentTarget

    // A native button acts on Enter and Space; Space would also scroll the page.
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault()
      this.toggle(event)
      return
    }

    const chips = this.chipsOf(chip)
    const index = chips.indexOf(chip)
    const next = {
      ArrowRight: chips[(index + 1) % chips.length],
      ArrowDown: chips[(index + 1) % chips.length],
      ArrowLeft: chips[(index - 1 + chips.length) % chips.length],
      ArrowUp: chips[(index - 1 + chips.length) % chips.length],
      Home: chips[0],
      End: chips[chips.length - 1]
    }[event.key]
    if (!next) return

    event.preventDefault()
    this.makeTabStop(next)
    next.focus()
  }

  toggle = (event) => {
    const chip = event.currentTarget
    const pressed = chip.getAttribute("aria-pressed") === "true"
    chip.setAttribute("aria-pressed", String(!pressed))
    this.makeTabStop(chip)

    chip.classList.remove("is-pressed")
    void chip.offsetWidth // restart the animation on quick repeated presses
    chip.classList.add("is-pressed")
    chip.addEventListener("animationend", () => chip.classList.remove("is-pressed"), { once: true })
  }

  // The chip becomes its list's only Tab stop.
  makeTabStop(chip) {
    for (const other of this.chipsOf(chip)) other.setAttribute("tabindex", other === chip ? "0" : "-1")
  }

  // The chips in the same list as this one.
  chipsOf(chip) {
    return this.chipTargets.filter((other) => other.closest("ul") === chip.closest("ul"))
  }
}
