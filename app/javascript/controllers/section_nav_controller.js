import { Controller } from "@hotwired/stimulus"

// Marks the sidebar link of the section being read (aria-current), so it can
// be highlighted, and moves the mark along as the page scrolls.
export default class extends Controller {
  static targets = ["link"]

  connect() {
    this.scheduled = false
    this.pinned = null
    this.settling = false

    window.addEventListener("scroll", this.onScroll, { passive: true })
    window.addEventListener("resize", this.onScroll, { passive: true })
    for (const type of ["wheel", "touchstart", "keydown"]) {
      window.addEventListener(type, this.unpin, { passive: true })
    }
    this.update()
  }

  disconnect() {
    window.removeEventListener("scroll", this.onScroll)
    window.removeEventListener("resize", this.onScroll)
    for (const type of ["wheel", "touchstart", "keydown"]) {
      window.removeEventListener(type, this.unpin)
    }
    clearTimeout(this.settleTimer)
  }

  // A clicked link stays marked while the page scrolls to its section, so the
  // mark doesn't run through the sections in between, and after it arrives,
  // since the last sections can't scroll up to the top. A scroll the visitor
  // starts afterwards hands the mark back to update().
  select(event) {
    this.pinned = event.currentTarget.hash.slice(1)
    this.mark(this.pinned)
    this.settle()
  }

  unpin = () => {
    if (this.settling || !this.pinned) return
    this.pinned = null
  }

  // The scroll to a clicked section is over once no scroll event has come
  // for a moment (wheel momentum from before the click included).
  settle() {
    this.settling = true
    clearTimeout(this.settleTimer)
    this.settleTimer = setTimeout(() => { this.settling = false }, 200)
  }

  onScroll = () => {
    if (this.settling) this.settle()
    if (this.scheduled) return
    this.scheduled = true
    requestAnimationFrame(() => {
      this.scheduled = false
      this.update()
    })
  }

  // The current section is the last one whose heading is above a reading
  // line. The line sits 30% down the window, but slides up near the top of
  // the page and down near the end, so the short first and last sections are
  // marked while they're in view.
  update() {
    if (this.pinned) return

    const headings = this.linkTargets.map((link) => document.getElementById(link.hash.slice(1))).filter(Boolean)
    if (headings.length === 0) return

    const height = window.innerHeight
    const scrolled = window.scrollY
    const left = document.documentElement.scrollHeight - height - scrolled

    let line = height * 0.3
    if (scrolled < height) line = Math.min(line, scrolled * 0.3)
    if (left < height) line = Math.max(line, height - left * 0.7)

    let current = headings[0]
    for (const heading of headings) {
      if (heading.getBoundingClientRect().top <= line) current = heading
    }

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
