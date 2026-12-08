import { Controller } from "@hotwired/stimulus"

// Touch screens have no hover, so two things stand in for it, marking a
// skill group or a job (.is-touched) the way the pointer does on a desktop:
// its shade and, on screens wide enough for it, its path ("../skl/"). One
// at a time. Marking an item changes no height (see .cv-path in cv.css), so
// it never makes the browser scroll the page by itself.
//
// - A tap marks the item tapped; a tap anywhere else clears it.
// - Scrolling clears it, and marks the html element .is-scrolling (which
//   also hides the section title's "../"). Once the page stops, the item
//   being read is marked, always in the highlighted section (whose title
//   shows "../"), so the title and the item never belong to different
//   sections; the section navigation, an outlet, says which section that
//   is. Which item depends on the direction: scrolling down, reading goes
//   on from the top of the screen, so it's the first item that starts on
//   screen; scrolling up, the visitor went back to what now sits at the
//   top, so it's the topmost item that is mostly in view. Failing that, the
//   one most in view.
const ITEMS = ".cv-skills > div, .cv-card:has(h3)"
const SETTLE_MS = 150

export default class extends Controller {
  static outlets = ["section-nav"]

  connect() {
    this.lastY = window.scrollY
    this.direction = "down"
    document.addEventListener("pointerdown", this.onPointerDown, { passive: true })

    if (window.matchMedia("(hover: none)").matches) {
      window.addEventListener("scroll", this.onScroll, { passive: true })
    }
  }

  disconnect() {
    document.removeEventListener("pointerdown", this.onPointerDown)
    window.removeEventListener("scroll", this.onScroll)
    clearTimeout(this.settleTimer)
    document.documentElement.classList.remove("is-scrolling")
  }

  onPointerDown = (event) => {
    if (event.pointerType === "mouse") return

    this.mark(event.target.closest(ITEMS))
  }

  onScroll = () => {
    const y = window.scrollY
    if (Math.abs(y - this.lastY) >= 2) this.direction = y > this.lastY ? "down" : "up"
    this.lastY = y

    if (!document.documentElement.classList.contains("is-scrolling")) {
      document.documentElement.classList.add("is-scrolling")
      this.mark(null)
    }

    clearTimeout(this.settleTimer)
    this.settleTimer = setTimeout(this.settle, SETTLE_MS)
  }

  settle = () => {
    document.documentElement.classList.remove("is-scrolling")
    this.mark(this.itemBeingRead())
  }

  itemBeingRead() {
    const section = this.hasSectionNavOutlet && this.sectionNavOutlet.highlightedSection
    if (!section) return null

    const height = window.innerHeight
    const onScreen = [...section.querySelectorAll(ITEMS)]
      .map((item) => {
        const rect = item.getBoundingClientRect()
        return { item, rect, visible: Math.min(rect.bottom, height) - Math.max(rect.top, 0) }
      })
      .filter(({ visible }) => visible > 0)

    const byDirection = this.direction === "down"
      ? onScreen.find(({ rect }) => rect.top >= 0 && rect.top < height * 0.6)
      : onScreen.find(({ rect, visible }) => visible >= rect.height / 2 || visible >= height * 0.4) // a job can be taller than the screen
    const mostInView = [...onScreen].sort((a, b) => b.visible - a.visible)[0]

    return (byDirection || mostInView)?.item
  }

  mark(item) {
    for (const marked of this.element.querySelectorAll(".is-touched")) {
      if (marked !== item) marked.classList.remove("is-touched")
    }
    item?.classList.add("is-touched")
  }
}
