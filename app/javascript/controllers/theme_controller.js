import { Controller } from "@hotwired/stimulus"

// A day/night switch: the pill at the top, or the words in the footer. The
// theme itself is set on <html data-theme> before the first paint
// (layouts/_theme_script); this switch flips it and remembers the
// visitor's choice. Until someone chooses, the page follows the system's
// setting, also when it changes.
// The "theme" localStorage key is read in layouts/_theme_script too: keep
// both.
const FADE_MS = 400
// One timer for every switch on the page: a press on one mustn't let the
// other's timer end the fade it started.
let fadeTimer

export default class extends Controller {
  static values = { darkNow: String, lightNow: String, toLight: String, toDark: String }

  // Either switch may change the theme, so each follows <html data-theme>
  // to keep its name up to date.
  connect() {
    this.element.hidden = false
    this.system = window.matchMedia("(prefers-color-scheme: light)")
    this.system.addEventListener("change", this.onSystemChange)
    this.observer = new MutationObserver(() => this.render())
    this.observer.observe(document.documentElement, { attributeFilter: ["data-theme"] })
    this.render()
  }

  disconnect() {
    this.system.removeEventListener("change", this.onSystemChange)
    this.observer.disconnect()
  }

  toggle() {
    const theme = this.theme === "dark" ? "light" : "dark"
    try { localStorage.setItem("theme", theme) } catch {} // private mode: just not remembered
    this.apply(theme)
  }

  onSystemChange = (event) => {
    const theme = event.matches ? "light" : "dark"
    if (this.savedTheme || theme === this.theme) return
    this.apply(theme)
  }

  // The colours fade to the new theme's (see .is-theme-changing in cv.css),
  // where the visitor allows motion. The class stays a little longer than
  // the fade: taking it away mid-fade would end the fade at once.
  apply(theme) {
    const root = document.documentElement
    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (!reduced) {
      root.classList.add("is-theme-changing")
      clearTimeout(fadeTimer)
      fadeTimer = setTimeout(() => root.classList.remove("is-theme-changing"), FADE_MS)
    }
    root.dataset.theme = theme
    root.style.colorScheme = theme
  }

  // The footer's switch has no values: its words are its name, and CSS
  // shows the right ones.
  render() {
    const dark = this.theme === "dark"
    if (this.hasDarkNowValue) this.element.setAttribute("aria-label", dark ? this.darkNowValue : this.lightNowValue)
    if (this.hasToLightValue) this.element.title = dark ? this.toLightValue : this.toDarkValue
  }

  get theme() {
    return document.documentElement.dataset.theme === "light" ? "light" : "dark"
  }

  get savedTheme() {
    try { return localStorage.getItem("theme") } catch { return null }
  }
}
