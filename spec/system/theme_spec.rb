require "rails_helper"

RSpec.describe "Light and dark theme", type: :system, js: true do
  def cdp(command, **params) = page.driver.browser.execute_cdp(command, **params)
  def prefer(scheme) = cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
  def theme = page.evaluate_script("document.documentElement.dataset.theme")
  # A switch animates: the theme changes once the transition has started.
  def expect_theme(name) = expect(page).to have_css("html[data-theme='#{name}']", visible: :all)

  # The browser is shared between specs: forget the saved choice. (Every
  # browser spec starts from a dark system setting, see system_specs.rb.)
  after do
    page.execute_script("localStorage.clear()")
    cdp("Emulation.setEmulatedMedia", media: "", features: [ { name: "prefers-color-scheme", value: "dark" } ])
  end

  # A system with no preference gets dark too: the script only picks light
  # when the system asks for it.
  it "is dark when the system is dark, with the switch on" do
    prefer("dark")
    visit "/"

    expect(theme).to eq("dark")
    expect(page).to have_css(".cv-theme[role='switch'][aria-checked='true']", text: "Dark theme")
  end

  it "follows a light system setting until the visitor chooses" do
    prefer("light")
    visit "/"

    expect(theme).to eq("light")
    expect(page).to have_css(".cv-theme[aria-checked='false'][title='Switch to dark theme']")
  end

  it "switches theme on a click and remembers the choice on the next visit" do
    prefer("dark")
    visit "/"
    find(".cv-theme").click

    expect_theme("light")
    expect(page).to have_css(".cv-theme[aria-checked='false']")

    visit "/pl"
    expect(theme).to eq("light")

    find(".cv-theme").click
    expect_theme("dark")
    expect(page).to have_css(".cv-theme[aria-checked='true'][title='Przełącz na jasny motyw']")
  end

  it "sits in the bottom right corner, the sun golden while the theme is light" do
    prefer("dark")
    visit "/"
    sun = -> { page.evaluate_script("getComputedStyle(document.querySelector('.cv-theme-sun')).color") }
    dark_sun = sun.call

    box = page.evaluate_script("(() => { const r = document.querySelector('.cv-theme').getBoundingClientRect(); return [innerWidth - r.right, innerHeight - r.bottom] })()")
    expect(box).to all(be_between(16, 40))

    find(".cv-theme").click
    expect(page).to have_css(".cv-theme[aria-checked='false']")
    expect(sun.call).to eq("rgb(217, 154, 0)")
    expect(dark_sun).not_to eq(sun.call)
  end

  it "spreads the new theme from the switch with a view transition" do
    prefer("dark")
    visit "/"
    page.execute_script(<<~JS)
      window.transitions = 0
      const start = document.startViewTransition.bind(document)
      document.startViewTransition = (update) => { window.transitions++; return start(update) }
    JS

    find(".cv-theme").click
    expect_theme("light")
    expect(page.evaluate_script("window.transitions")).to eq(1)
    expect(page.evaluate_script("document.documentElement.style.getPropertyValue('--cv-reveal-x')")).to end_with("px")
  end

  it "changes the theme at once when the visitor asks for reduced motion" do
    cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: "dark" }, { name: "prefers-reduced-motion", value: "reduce" } ])
    visit "/"
    page.execute_script("document.startViewTransition = () => { throw new Error('animated') }")

    find(".cv-theme").click
    expect(theme).to eq("light")
  end

  # WCAG AA: 4.5:1 for text, in both themes.
  %w[dark light].each do |scheme|
    it "keeps every text colour at 4.5:1 or more on the #{scheme} background" do
      prefer(scheme)
      visit "/"

      ratios = page.evaluate_script(<<~JS)
        (() => {
          const rgb = (c) => c.match(/[\\d.]+/g).slice(0, 3).map(Number)
          const lum = ([r, g, b]) => [r, g, b].map((v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4 })
            .reduce((sum, v, i) => sum + v * [0.2126, 0.7152, 0.0722][i], 0)
          const ratio = (a, b) => { const [x, y] = [lum(rgb(a)), lum(rgb(b))].sort((m, n) => n - m); return (x + 0.05) / (y + 0.05) }
          const style = getComputedStyle(document.documentElement)
          const background = style.getPropertyValue("--cv-background")
          const probe = document.createElement("span"); document.body.append(probe)
          const colour = (name) => { probe.style.color = `var(${name})`; return getComputedStyle(probe).color }
          const bg = (() => { probe.style.color = background; return getComputedStyle(probe).color })()
          return Object.fromEntries(["--cv-heading", "--cv-text", "--cv-muted", "--cv-accent", "--cv-available"]
            .map((name) => [name, Math.round(ratio(colour(name), bg) * 100) / 100]))
        })()
      JS

      expect(ratios.values).to all(be >= 4.5), ratios.inspect
    end
  end

  it "prints black on white in the light theme too" do
    prefer("light")
    visit "/"
    cdp("Emulation.setEmulatedMedia", media: "print", features: [ { name: "prefers-color-scheme", value: "light" } ])

    colours = page.evaluate_script("[getComputedStyle(document.body).color, getComputedStyle(document.querySelector('.cv-summary')).color]")
    expect(colours).to all(eq("rgb(0, 0, 0)"))
  end
end
