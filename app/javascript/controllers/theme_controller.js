import { Controller } from "@hotwired/stimulus"

// The day/night switch. The theme itself is set on
// <html data-theme> before the first paint (cv/_theme_script); this switch
// flips it and remembers the visitor's choice. Until someone chooses, the
// page follows the system's setting, also when it changes.
// The "theme" localStorage key is read in cv/_theme_script too: keep both.
export default class extends Controller {
  static values = { darkNow: String, lightNow: String, toLight: String, toDark: String }

  connect() {
    this.element.hidden = false
    this.system = window.matchMedia("(prefers-color-scheme: light)")
    this.system.addEventListener("change", this.onSystemChange)
    this.render()
  }

  disconnect() {
    this.system.removeEventListener("change", this.onSystemChange)
  }

  toggle() {
    const theme = this.theme === "dark" ? "light" : "dark"
    try { localStorage.setItem("theme", theme) } catch {} // private mode: just not remembered
    this.apply(theme)
  }

  onSystemChange = (event) => {
    if (this.savedTheme) return
    this.apply(event.matches ? "light" : "dark")
  }

  // The new theme spreads from the switch (see ::view-transition-new in
  // cv.css), where the browser can and the visitor allows motion.
  apply(theme) {
    const change = () => {
      document.documentElement.dataset.theme = theme
      this.render()
    }
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (!document.startViewTransition || reduced) return change()

    const box = this.element.getBoundingClientRect()
    const root = document.documentElement.style
    root.setProperty("--cv-reveal-x", `${box.left + box.width / 2}px`)
    root.setProperty("--cv-reveal-y", `${box.top + box.height / 2}px`)
    document.startViewTransition(change)
  }

  render() {
    const dark = this.theme === "dark"
    this.element.setAttribute("aria-label", dark ? this.darkNowValue : this.lightNowValue)
    this.element.title = dark ? this.toLightValue : this.toDarkValue
  }

  get theme() {
    return document.documentElement.dataset.theme === "light" ? "light" : "dark"
  }

  get savedTheme() {
    try { return localStorage.getItem("theme") } catch { return null }
  }
}
