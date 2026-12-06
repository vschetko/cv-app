import { Controller } from "@hotwired/stimulus"

// Marks the sidebar link of the section being read (aria-current), so it can
// be highlighted, and moves the mark along as the page scrolls.
export default class extends Controller {
  static targets = ["link"]

  connect() {
    this.update = this.update.bind(this)
    this.unpin = this.unpin.bind(this)
    this.scheduled = false

    window.addEventListener("scroll", this.onScroll, { passive: true })
    window.addEventListener("resize", this.onScroll, { passive: true })
    // A scroll the visitor makes themselves ends a link's pin (see select).
    for (const type of ["wheel", "touchmove", "keydown"]) {
      window.addEventListener(type, this.unpin, { passive: true })
    }
    this.update()
  }

  disconnect() {
    window.removeEventListener("scroll", this.onScroll)
    window.removeEventListener("resize", this.onScroll)
    for (const type of ["wheel", "touchmove", "keydown"]) {
      window.removeEventListener(type, this.unpin)
    }
  }

  // Near the end of the page the last sections can't scroll up to the top,
  // so a clicked link stays marked until the visitor scrolls on their own.
  select(event) {
    this.pinned = event.currentTarget.hash.slice(1)
    this.mark(this.pinned)
  }

  unpin() {
    this.pinned = null
  }

  onScroll = () => {
    if (this.scheduled) return
    this.scheduled = true
    requestAnimationFrame(() => {
      this.scheduled = false
      this.update()
    })
  }

  update() {
    if (this.pinned) return

    const headings = this.linkTargets.map((link) => document.getElementById(link.hash.slice(1))).filter(Boolean)
    if (headings.length === 0) return

    const atBottom = window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 2
    const line = window.innerHeight * 0.3
    let current = headings[0]
    for (const heading of headings) {
      if (heading.getBoundingClientRect().top <= line) current = heading
    }
    if (atBottom) current = headings[headings.length - 1]

    this.mark(current.id)
  }

  mark(id) {
    for (const link of this.linkTargets) {
      if (link.hash.slice(1) === id) {
        link.setAttribute("aria-current", "location")
      } else {
        link.removeAttribute("aria-current")
      }
    }
  }
}
