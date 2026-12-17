import { Controller } from "@hotwired/stimulus"

const CHOICES = ["system", "light", "dark"]

// Cycles the colour theme: system → light → dark. The choice lives in
// localStorage and on <html data-theme>; the "dark" class drives the styles.
// The inline script in the layout applies the same rule before first paint.
export default class extends Controller {
  connect() {
    this.media = window.matchMedia("(prefers-color-scheme: dark)")
    this.follow = () => this.apply()
    this.media.addEventListener("change", this.follow)
    this.apply()
  }

  disconnect() {
    this.media.removeEventListener("change", this.follow)
  }

  cycle() {
    const next = CHOICES[(CHOICES.indexOf(this.choice) + 1) % CHOICES.length]
    try { localStorage.setItem("theme", next) } catch {}
    this.apply()
  }

  apply() {
    const choice = this.choice
    const root = document.documentElement
    root.dataset.theme = choice
    root.classList.toggle("dark", choice === "dark" || (choice === "system" && this.media.matches))
  }

  get choice() {
    let stored = null
    try { stored = localStorage.getItem("theme") } catch {}
    return CHOICES.includes(stored) ? stored : "system"
  }
}
