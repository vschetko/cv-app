// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// iOS Safari applies :active styles (the skill chips' press effect) only when
// the page listens for touches; an empty passive listener is enough.
document.addEventListener("touchstart", () => {}, { passive: true })
