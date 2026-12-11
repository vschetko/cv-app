import { Controller } from "@hotwired/stimulus"

// The language switch opens the other language at the section being read:
// the sections have the same ids in every language, so the link gets that
// section as its fragment ("/pl#experience"). At the first section there is
// none, and the page opens at the top. A Variant's query ("?for=…") stays.
// Without JavaScript the link is plain.
//
// The section navigation is an outlet: whichever connects first, the switch
// starts from its current section, then follows its "read" events.
export default class extends Controller {
  static outlets = ["section-nav"]

  sectionNavOutletConnected(nav) {
    this.show(nav.readingState)
  }

  follow({ detail }) {
    this.show(detail)
  }

  show(state) {
    if (!state) return
    const url = new URL(this.element.href)
    url.hash = state.first ? "" : state.section
    this.element.href = url.pathname + url.search + url.hash
  }
}
