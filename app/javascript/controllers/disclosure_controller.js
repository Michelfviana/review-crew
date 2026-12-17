import { Controller } from "@hotwired/stimulus"

// A live refresh morphs the page towards the server's HTML, which never says a
// <details> is open. Keep what the reader opened.
export default class extends Controller {
  keepOpen(event) {
    if (event.detail.attributeName === "open") event.preventDefault()
  }
}
