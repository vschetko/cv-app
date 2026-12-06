import { Controller } from "@hotwired/stimulus"

// The language switch opens the other language at the section being read:
// the sections have the same ids in every language, so the link gets that
// section as its fragment ("/pl#experience"). At the first section there is
// none, and the page opens at the top. Without JavaScript the link is plain.
export default class extends Controller {
  follow({ detail: { section, first } }) {
    const url = new URL(this.element.href)
    url.hash = first ? "" : section
    this.element.href = url.pathname + url.hash
  }
}
