# Chrome DevTools calls for browser specs: emulated media (print, the
# system's colour scheme, reduced motion) and anything else through cdp.
module BrowserEmulation
  def cdp(command, **params) = page.driver.browser.execute_cdp(command, **params)

  # Starts from what every browser spec assumes: screen, a dark system theme.
  def emulate_media(media = "", color_scheme: "dark", reduced_motion: nil)
    features = [ { name: "prefers-color-scheme", value: color_scheme } ]
    features << { name: "prefers-reduced-motion", value: reduced_motion } if reduced_motion
    cdp("Emulation.setEmulatedMedia", media: media, features: features)
  end
end

# System specs run with rack_test (fast, no browser) by default.
# Tag a spec with `js: true` to run it in headless Chrome, only for
# features that need JavaScript (countdown, drag-to-reorder).
RSpec.configure do |config|
  config.include BrowserEmulation, type: :system

  config.before(:each, type: :system) do
    driven_by :rack_test
  end

  # Headless Chrome reports no mouse, so `@media (hover: hover)` styles
  # wouldn't apply; these settings make it report a mouse.
  config.before(:each, :js, type: :system) do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1000 ] do |options|
      options.add_argument("--blink-settings=primaryHoverType=2,availableHoverTypes=2,primaryPointerType=4,availablePointerTypes=4")
      options.add_option("goog:loggingPrefs", { browser: "ALL" })
    end
    # Headless Chrome reports a light system theme; specs start from dark,
    # the page's own default. Theme specs set their own preference.
    emulate_media
  end
end
