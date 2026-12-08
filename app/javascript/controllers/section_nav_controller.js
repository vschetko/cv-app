import { Controller } from "@hotwired/stimulus"

// Highlights one section at a time, with its link in the sidebar: the
// section last under the pointer, or else the section being read. The
// pointer leaving the CV keeps its last section highlighted; scrolling
// hands the highlight back to the section being read. The link of the
// section being read is also marked aria-current, for screen readers.
export default class extends Controller {
  static targets = ["link"]

  connect() {
    this.headings = this.ids.map((id) => document.getElementById(id)).filter(Boolean)
    this.sections = this.headings.map((heading) => heading.closest("section")).filter(Boolean)
    this.touchScreen = window.matchMedia("(hover: none)")
    this.scheduled = false
    this.pinned = null
    this.settling = false
    this.reading = null
    this.hovered = null
    // A pointer resting over the page when it loads counts as hovering it;
    // hover only counts once the visitor has moved the mouse.
    this.pointerMoved = false
    window.addEventListener("pointermove", this.onPointerMove, { passive: true })

    window.addEventListener("scroll", this.onScroll, { passive: true })
    window.addEventListener("resize", this.onScroll, { passive: true })
    for (const type of ["wheel", "touchstart", "keydown"]) {
      window.addEventListener(type, this.unpin, { passive: true })
    }
    for (const section of this.sections) {
      section.addEventListener("mouseenter", this.onEnter)
    }
    this.update()
  }

  disconnect() {
    window.removeEventListener("pointermove", this.onPointerMove)
    window.removeEventListener("scroll", this.onScroll)
    window.removeEventListener("resize", this.onScroll)
    for (const type of ["wheel", "touchstart", "keydown"]) {
      window.removeEventListener(type, this.unpin)
    }
    for (const section of this.sections) {
      section.removeEventListener("mouseenter", this.onEnter)
    }
    clearTimeout(this.settleTimer)
  }

  // The section ids, in the order of the links.
  get ids() {
    return this.linkTargets.map((link) => link.hash.slice(1))
  }

  // A clicked link stays the reading position while the page scrolls to its
  // section, so the mark doesn't run through the sections in between, and
  // after it arrives, since the last sections can't scroll up to the top. A
  // scroll the visitor starts afterwards hands it back to update().
  select(event) {
    this.pinned = event.currentTarget.hash.slice(1)
    this.hovered = null
    this.setReading(this.pinned)
    this.settle()
  }

  unpin = () => {
    if (!this.settling) this.pinned = null
  }

  // The scroll to a clicked section is over once no scroll event has come
  // for a moment (wheel momentum from before the click included).
  settle() {
    this.settling = true
    clearTimeout(this.settleTimer)
    this.settleTimer = setTimeout(() => {
      this.settling = false
    }, 200)
  }

  // The browser also sends pointer events of its own, with the pointer
  // where it was; a move changes its position (or reports a movement).
  onPointerMove = (event) => {
    const last = this.lastPointer
    this.lastPointer = { x: event.clientX, y: event.clientY }
    const moved = event.movementX !== 0 || event.movementY !== 0 ||
      (last && (last.x !== event.clientX || last.y !== event.clientY))
    if (this.pointerMoved || !moved) return

    this.pointerMoved = true
    window.removeEventListener("pointermove", this.onPointerMove)
    this.render()
  }

  // Leaving a section changes nothing: the pointer either enters the next
  // one (a new hover) or leaves the CV, and then its last section stays
  // highlighted. Falling back to the section being read would jump the
  // highlight somewhere the visitor isn't looking (at the end of the page,
  // always to the last section).
  onEnter = (event) => {
    this.hovered = event.currentTarget.getAttribute("aria-labelledby")
    this.render()
  }

  onScroll = () => {
    if (this.settling) this.settle()
    if (this.scheduled) return
    this.scheduled = true
    requestAnimationFrame(() => {
      this.scheduled = false
      this.endHover()
      this.update()
    })
  }

  // Scrolling ends a hover, so the reading position takes over, unless the
  // pointer still rests on a section (the browser sends that section an
  // enter of its own when the content moves under the pointer). On a touch
  // screen a tap counts as hovering its section, and only scrolling ends it.
  endHover() {
    if (!this.touchScreen.matches && this.sections.some((section) => section.matches(":hover"))) return
    this.hovered = null
  }

  // The section being read is the last one whose heading is above a reading
  // line. The line sits 30% down the window, but slides up near the top of
  // the page and down near the end, so the short first and last sections
  // get their turn while they're in view. On a window almost as tall as the
  // page both apply; then the line goes from one to the other as the page
  // scrolls, so the first section is read at the top and the last at the end.
  update() {
    if (this.pinned) return this.render()

    if (this.headings.length === 0) return

    const height = window.innerHeight
    const scrolled = window.scrollY
    const left = document.documentElement.scrollHeight - height - scrolled

    const middle = height * 0.3
    const nearTop = scrolled < height
    const nearEnd = left < height
    const topLine = Math.min(middle, scrolled * 0.3)
    const endLine = Math.max(middle, height - left * 0.7)

    let line = middle
    if (nearTop && nearEnd) {
      const progress = scrolled + left > 0 ? scrolled / (scrolled + left) : 0
      line = topLine + (endLine - topLine) * progress
    } else if (nearTop) {
      line = topLine
    } else if (nearEnd) {
      line = endLine
    }

    let current = this.headings[0]
    for (const heading of this.headings) {
      if (heading.getBoundingClientRect().top <= line) current = heading
    }

    this.setReading(current.id)
  }

  // Announces a change of the section being read as "section-nav:read"
  // (the language switch follows it).
  setReading(id) {
    const changed = id !== this.reading
    this.reading = id
    this.render()
    if (changed) this.announce()
  }

  announce() {
    if (this.reading) this.dispatch("read", { detail: this.readingState })
  }

  // The section being read, and whether it is the first one. A controller
  // connected later reads this through an outlet (see language-switch).
  get readingState() {
    return this.reading && { section: this.reading, first: this.reading === this.ids[0] }
  }

  // The id of the highlighted section's heading.
  get highlighted() {
    return (this.pointerMoved && this.hovered) || this.reading
  }

  // The highlighted section. touch-focus reads this through an outlet.
  get highlightedSection() {
    return this.sections.find((section) => section.getAttribute("aria-labelledby") === this.highlighted)
  }

  render() {
    const highlighted = this.highlighted
    for (const link of this.linkTargets) {
      const id = link.hash.slice(1)
      // Only on change: render() runs on every scroll frame.
      if (id === this.reading) {
        if (!link.hasAttribute("aria-current")) link.setAttribute("aria-current", "location")
      } else {
        link.removeAttribute("aria-current")
      }
      link.classList.toggle("is-highlighted", id === highlighted)
    }
    for (const section of this.sections) {
      section.classList.toggle("is-highlighted", section.getAttribute("aria-labelledby") === highlighted)
    }
  }
}
