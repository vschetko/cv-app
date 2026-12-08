require "rails_helper"

RSpec.describe "Light and dark theme", type: :system, js: true do
  def prefer(scheme) = emulate_media(color_scheme: scheme)
  def theme = page.evaluate_script("document.documentElement.dataset.theme")
  # A switch animates: the theme changes once the transition has started.
  def expect_theme(name) = expect(page).to have_css("html[data-theme='#{name}']", visible: :all)

  # The browser is shared between specs: forget the saved choice. (Every
  # browser spec starts from a dark system setting, see system_specs.rb.)
  after do
    page.execute_script("localStorage.clear()")
    emulate_media
  end

  # A system with no preference gets dark too: the script only picks light
  # when the system asks for it.
  it "is dark when the system is dark, the switch named after it" do
    prefer("dark")
    visit "/"

    expect(theme).to eq("dark")
    expect(page).to have_css(".cv-theme[aria-label='Theme: dark. Switch to light theme']")
  end

  it "follows a light system setting until the visitor chooses" do
    prefer("light")
    visit "/"

    expect(theme).to eq("light")
    expect(page).to have_css(".cv-theme[aria-label='Theme: light. Switch to dark theme'][title='Switch to dark theme']")
  end

  it "switches theme on a click and remembers the choice on the next visit" do
    prefer("dark")
    visit "/"
    find(".cv-theme").click

    expect_theme("light")
    expect(page).to have_css(".cv-theme[aria-label='Theme: light. Switch to dark theme']")

    visit "/pl"
    expect(theme).to eq("light")

    find(".cv-theme").click
    expect_theme("dark")
    expect(page).to have_css(".cv-theme[aria-label='Motyw: ciemny. Przełącz na jasny motyw'][title='Przełącz na jasny motyw']")
  end

  { "a wide screen" => [ 1400, 1000, false ], "a phone" => [ 390, 844, true ] }.each do |screen, (width, height, mobile)|
    it "pins both switches to the top right corner on #{screen}, the day/night one under the language one" do
      cdp("Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 2, mobile: mobile)
      prefer("dark")
      visit "/"
      box = ->(selector) { page.evaluate_script("JSON.parse(JSON.stringify(document.querySelector('#{selector}').getBoundingClientRect()))") }
      shown_icons = -> { page.evaluate_script("[...document.querySelectorAll('.cv-theme-icon')].filter((i) => getComputedStyle(i).display !== 'none').map((i) => i.classList[1])") }

      page.execute_script("window.scrollTo({ top: 1500, behavior: 'instant' })")
      language, switch = box.call(".cv-language"), box.call(".cv-theme")
      expect(language["top"]).to be < 20
      expect(page.evaluate_script("document.documentElement.clientWidth") - language["right"]).to be < 20 # inside the scrollbar
      expect(switch["right"]).to be_within(0.5).of(language["right"])
      expect(switch["top"] - language["bottom"]).to be_between(10, 20)
      expect(switch["height"]).to be_within(1).of(language["height"])
      expect(shown_icons.call).to eq([ "cv-theme-sun" ])

      find(".cv-theme").click
      expect_theme("light")
      expect(shown_icons.call).to eq([ "cv-theme-moon" ])
    ensure
      cdp("Emulation.clearDeviceMetricsOverride")
    end
  end

  it "switches theme from the words in the footer too, keeping both switches' names in step" do
    prefer("dark")
    visit "/pl"
    footer = find(".cv-footer-theme")
    expect(footer).to have_text("Jasny motyw", exact: true)

    footer.click
    expect_theme("light")
    expect(footer).to have_text("Ciemny motyw", exact: true)
    expect(page).to have_css(".cv-theme[aria-label='Motyw: jasny. Przełącz na ciemny motyw']")
    expect(page.evaluate_script("localStorage.getItem('theme')")).to eq("light")

    find(".cv-theme").click
    expect_theme("dark")
    expect(footer).to have_text("Jasny motyw", exact: true)
  end

  # No View Transition: its page snapshots look blurry and can shift by a
  # pixel on high-density screens. The live page's colours fade instead.
  it "fades the colours to the new theme on the live page" do
    prefer("dark")
    visit "/"
    page.execute_script(<<~JS)
      window.snapshots = 0
      if (document.startViewTransition) document.startViewTransition = () => { window.snapshots++ }
      window.backgrounds = []
      const sample = () => {
        window.backgrounds.push(getComputedStyle(document.documentElement).getPropertyValue("--cv-background"))
        if (window.backgrounds.length < 40) requestAnimationFrame(sample)
      }
      window.startSampling = () => requestAnimationFrame(sample)
    JS

    page.execute_script("window.startSampling(); document.querySelector('.cv-theme').click()")
    expect_theme("light")
    sleep 1

    backgrounds = page.evaluate_script("window.backgrounds").uniq
    expect(backgrounds.first).to eq("rgb(11, 18, 32)")
    expect(backgrounds.last).to eq("rgb(232, 237, 244)")
    expect(backgrounds.size).to be > 3 # colours in between
    expect(page.evaluate_script("window.snapshots")).to eq(0)
    expect(page).to have_no_css("html.is-theme-changing", visible: :all)
  end

  it "lets a second switch's press finish its fade, whichever switch came first" do
    prefer("dark")
    visit "/"
    page.execute_script("document.querySelector('.cv-footer-theme').click()")
    sleep 0.3
    page.execute_script("document.querySelector('.cv-theme').click()")
    sleep 0.2 # past the first press's 400ms

    expect(page).to have_css("html.is-theme-changing", visible: :all)
    expect(page).to have_no_css("html.is-theme-changing", visible: :all, wait: 1)
  end

  it "gives the browser the theme's colour scheme before the styles load, and on every switch" do
    prefer("dark")
    visit "/"
    page.execute_script("localStorage.setItem('theme', 'light')")
    visit "/"
    expect(page.evaluate_script("document.documentElement.style.colorScheme")).to eq("light")

    find(".cv-theme").click
    expect_theme("dark")
    expect(page.evaluate_script("document.documentElement.style.colorScheme")).to eq("dark")
  end

  it "changes the theme at once when the visitor asks for reduced motion" do
    emulate_media(reduced_motion: "reduce")
    visit "/"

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
    emulate_media("print", color_scheme: "light")

    colours = page.evaluate_script("[getComputedStyle(document.body).color, getComputedStyle(document.querySelector('.cv-summary')).color]")
    expect(colours).to all(eq("rgb(0, 0, 0)"))
  end
  context "on a phone" do
    before { cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 2, mobile: true) }
    after { cdp("Emulation.clearDeviceMetricsOverride") }

    it "lets the whole height of the language pill open the other language" do
      visit "/"
      link = page.evaluate_script("(() => { const p = document.querySelector('.cv-language').getBoundingClientRect(), l = document.querySelector('.cv-language a').getBoundingClientRect(); return [p.height, l.height, l.width] })()")

      expect(link[1]).to be_within(1).of(link[0] - 2) # all of the pill inside its border
      expect(link[2]).to be >= 28
    end

    it "keeps the languages at least 10px apart" do
      visit "/"
      edges = page.evaluate_script("[...document.querySelectorAll('.cv-language > *')].map((e) => { const r = e.getBoundingClientRect(); return [r.left, r.right] })")

      edges.each_cons(2) { |(_, right), (left, _)| expect(left - right).to be >= 10 }
    end
  end
end
