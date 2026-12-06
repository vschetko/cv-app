require "rails_helper"

RSpec.describe "Paths on touch screens", type: :system, js: true do
  def cdp(command, **params) = page.driver.browser.execute_cdp(command, **params)

  # A phone: no hover, a coarse pointer. The browser is shared between specs.
  before do
    cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 2, mobile: true)
    cdp("Emulation.setTouchEmulationEnabled", enabled: true, maxTouchPoints: 5)
  end

  after do
    cdp("Emulation.setTouchEmulationEnabled", enabled: false)
    cdp("Emulation.clearDeviceMetricsOverride")
  end

  # Scrolls the way a finger does: the page only counts scrolling that
  # follows a gesture (see touch_focus_controller).
  def scroll_to(top)
    page.execute_script(<<~JS)
      window.dispatchEvent(new Event("touchmove"))
      window.scrollTo({ top: #{top}, behavior: "instant" })
    JS
  end

  # Scrolls so that the top of the skill group named `name` is `offset` px
  # above the top of the screen, arriving from `from` px further on.
  def scroll_past(name, offset:, from:)
    top = page.evaluate_script(<<~JS)
      [...document.querySelectorAll(".cv-skills dt")].find((dt) => dt.textContent.includes("#{name}"))
        .closest("div").getBoundingClientRect().top + window.scrollY + #{offset}
    JS
    scroll_to(top + from)
    sleep 0.05
    scroll_to(top)
  end

  def marked_group = find(".cv-skills > div.is-touched dt").text

  it "hides the paths while scrolling and shows them once the page stops" do
    visit "/"
    scroll_past("Data", offset: -40, from: 300)
    expect(page).to have_css(".cv-skills > div.is-touched", count: 1)

    # Record, as it happens, whether an item was marked while scrolling.
    page.execute_script(<<~JS)
      window.marksWhileScrolling = []
      new MutationObserver(() => {
        if (document.documentElement.classList.contains("is-scrolling")) {
          window.marksWhileScrolling.push(document.querySelectorAll(".is-touched").length)
        }
      }).observe(document.documentElement, { subtree: true, attributeFilter: ["class"] })
    JS
    scroll_past("Cloud", offset: -40, from: -300)

    expect(page).to have_no_css("html.is-scrolling", visible: :all)
    expect(page).to have_css(".cv-skills > div.is-touched", count: 1)
    marks = page.evaluate_script("window.marksWhileScrolling")
    expect(marks).not_to be_empty
    expect(marks).to all(eq(0))
  end

  it "after scrolling down, marks the first group that starts on screen" do
    visit "/"
    scroll_past("Data", offset: 20, from: -300) # Data's top is cut off by 20px

    expect(marked_group).to eq("Cloud & DevOps")
  end

  it "after scrolling up, marks the group at the top that is mostly in view" do
    visit "/"
    scroll_past("Data", offset: 20, from: 300)

    expect(marked_group).to eq("Data")
  end

  it "only ever marks an item of the section whose title is highlighted" do
    visit "/"
    height = page.evaluate_script("document.documentElement.scrollHeight - innerHeight")
    mismatches = []

    (0..height).step(200).each do |top|
      scroll_to(top)
      expect(page).to have_no_css("html.is-scrolling", visible: :all)
      sleep 0.05

      state = page.evaluate_script(<<~JS)
        (() => {
          const item = document.querySelector(".is-touched")
          const highlighted = document.querySelector("section.is-highlighted")
          return { item: item?.closest("section").getAttribute("aria-labelledby") ?? null,
                   title: highlighted?.getAttribute("aria-labelledby") ?? null }
        })()
      JS
      mismatches << [ top, state ] if state["item"] && state["item"] != state["title"]
    end

    expect(mismatches).to eq([])
  end

  it "settles at the bottom of the page instead of looping" do
    visit "/"
    scroll_to("document.documentElement.scrollHeight")
    expect(page).to have_no_css("html.is-scrolling", visible: :all)
    sleep 0.5 # let the marking finish; a loop would go on changing classes

    page.execute_script(<<~JS)
      window.changes = []
      new MutationObserver((records) => records.forEach((r) => window.changes.push(`${r.target.tagName}.${r.oldValue} -> ${r.target.className}`)))
        .observe(document.documentElement, { subtree: true, attributeFilter: ["class"], attributeOldValue: true })
    JS
    sleep 1.5

    expect(page.evaluate_script("window.changes")).to eq([])
  end

  it "ignores scrolling the browser does on its own" do
    visit "/"
    scroll_past("Data", offset: -40, from: 300)
    expect(page).to have_css(".cv-skills > div.is-touched", count: 1)

    page.execute_script("window.scrollBy({ top: 30, behavior: 'instant' })") # no gesture before it
    sleep 0.3

    expect(page).to have_no_css("html.is-scrolling", visible: :all)
    expect(page).to have_css(".cv-skills > div.is-touched", count: 1)
  end

  [ 430, 390, 360, 320 ].each do |width|
    it "keeps every title's height when its path opens, #{width}px wide" do
      cdp("Emulation.setDeviceMetricsOverride", width: width, height: 800, deviceScaleFactor: 2, mobile: true)
      visit "/"
      heights = -> { page.evaluate_script("[...document.querySelectorAll('.cv-card:has(h3) h3, .cv-skills dt')].map(e => e.getBoundingClientRect().height)") }

      closed = heights.call
      page.execute_script("document.querySelectorAll('.cv-card:has(h3), .cv-skills > div').forEach(e => e.classList.add('is-touched'))")
      sleep 0.8 # let the paths finish opening

      expect(heights.call).to eq(closed)
    end
  end
end
