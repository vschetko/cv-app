require "rails_helper"

RSpec.describe "Section navigation", type: :system, js: true do
  def scroll_to(top)
    page.execute_script("window.scrollTo({ top: #{top}, behavior: 'instant' })")
  end

  def heading_top(id)
    page.evaluate_script("Math.round(document.getElementById('#{id}').getBoundingClientRect().top + window.scrollY)")
  end

  # Moves the mouse onto an element, in two steps: hover only counts once the
  # pointer has moved, and a single simulated move doesn't change position.
  def move_mouse_to(element)
    page.driver.browser.action.move_to(element.native, 0, -5).move_to(element.native).perform
  end

  def expect_current(id)
    expect(page).to have_css(%(.cv-nav a[aria-current="location"][href="##{id}"]))
    expect(page).to have_css(".cv-nav a[aria-current]", count: 1)
  end

  it "marks the link of the section being read as the page scrolls" do
    visit "/"
    expect_current("summary")

    scroll_to(heading_top("experience") - 10)
    expect_current("experience")

    scroll_to(heading_top("skills") - 10)
    expect_current("skills")
  end

  it "keeps the short first section marked while it is in view" do
    visit "/"
    scroll_to(100)

    expect_current("summary")
  end

  it "marks the last section at the end of the page" do
    visit "/"
    scroll_to("document.documentElement.scrollHeight")

    expect_current("projects")
  end

  it "moves the mark straight to a clicked link, not through the sections in between" do
    visit "/"
    page.execute_script(<<~JS)
      window.marked = []
      new MutationObserver((records) => {
        for (const record of records) {
          if (record.target.hasAttribute("aria-current")) window.marked.push(record.target.hash)
        }
      }).observe(document.querySelector(".cv-nav"), { subtree: true, attributeFilter: ["aria-current"] })
    JS

    click_link "Education"
    sleep 1.5 # let the smooth scroll finish

    expect(page.evaluate_script("window.marked")).to eq([ "#education" ])
    expect_current("education")
  end

  it "shades the section being read, and a clicked one, with no animation on arrival" do
    visit "/"
    expect(page).to have_css('section.is-highlighted[aria-labelledby="summary"]')

    scroll_to(heading_top("experience") - 10)
    expect(page).to have_css('section.is-highlighted[aria-labelledby="experience"]')
    expect(page).to have_css("section.is-highlighted", count: 1)

    page.execute_script(<<~JS)
      window.animated = []
      document.addEventListener("animationstart", (e) => window.animated.push(e.animationName))
    JS
    click_link "Skills"

    expect(page).to have_css('section.is-highlighted[aria-labelledby="skills"]')
    sleep 1.5 # let the scroll finish
    expect(page.evaluate_script("window.animated")).to eq([])
  end

  it "highlights only the section under the pointer, keeping the reading position for screen readers" do
    visit "/"
    expect(page).to have_css('section.is-highlighted[aria-labelledby="summary"]')

    move_mouse_to(find("section[aria-labelledby='skills'] h2"))

    expect(page).to have_css('section.is-highlighted[aria-labelledby="skills"]')
    expect(page).to have_css("section.is-highlighted", count: 1)
    expect(page).to have_css('.cv-nav a.is-highlighted[href="#skills"]')
    expect(page).to have_css(".cv-nav a.is-highlighted", count: 1)
    expect_current("summary")
  end

  it "keeps the last section under the pointer highlighted when the pointer leaves the CV, until the page scrolls" do
    visit "/"
    scroll_to("document.documentElement.scrollHeight")
    expect_current("projects")

    move_mouse_to(find("section[aria-labelledby='languages'] h2"))
    expect(page).to have_css('section.is-highlighted[aria-labelledby="languages"]')

    move_mouse_to(find(".cv-sidebar h1"))
    sleep 0.3
    expect(page).to have_css('section.is-highlighted[aria-labelledby="languages"]')
    expect(page).to have_css("section.is-highlighted", count: 1)

    scroll_to("document.documentElement.scrollHeight - window.innerHeight - 5")
    expect(page).to have_css('section.is-highlighted[aria-labelledby="projects"]')
  end

  it "shades the highlighted section only beside the sidebar, not on narrow screens" do
    shade = "getComputedStyle(document.querySelector('#summary + .cv-section-body'), '::before').opacity"
    visit "/"
    expect(page).to have_css('section.is-highlighted[aria-labelledby="summary"]')
    sleep 0.5 # let the shade fade in
    expect(page.evaluate_script(shade)).to eq("1")

    page.current_window.resize_to(800, 1000)
    sleep 0.5
    expect(page).to have_css('section.is-highlighted[aria-labelledby="summary"]')
    expect(page.evaluate_script(shade)).to eq("0")
  ensure
    page.current_window.resize_to(1400, 1000)
  end

  it "opens an item's path beside its title, without moving the title's text" do
    visit "/"
    text_positions = lambda do
      page.evaluate_script(<<~JS)
        [...document.querySelectorAll(".cv-skills dt, .cv-card h3")].map((title) => {
          const range = document.createRange()
          range.selectNodeContents(title)
          range.setStartAfter(title.querySelector(".cv-path"))
          const rect = range.getBoundingClientRect()
          return [ rect.left + scrollX, rect.top + scrollY, rect.height ].map(Math.round)
        })
      JS
    end
    closed = text_positions.call

    page.execute_script("document.querySelectorAll('.cv-skills > div, .cv-card:has(h3)').forEach(e => e.classList.add('is-touched'))")
    sleep 0.8 # let the paths finish opening

    expect(text_positions.call).to eq(closed)
    expect(page.evaluate_script("getComputedStyle(document.querySelector('.cv-skills dt .cv-char:last-child')).opacity")).to eq("1")
  end

  it "shades only the skill group under the pointer, not the whole Skills section" do
    visit "/"
    groups = all(".cv-skills > div")
    groups[2].hover
    sleep 0.5 # let the shade fade in

    shades = page.evaluate_script("[...document.querySelectorAll('.cv-skills > div')].map(g => getComputedStyle(g, '::before').opacity)")
    section_shade = page.evaluate_script("getComputedStyle(document.querySelector('#skills + .cv-section-body'), '::before').display")
    expect(shades).to eq(%w[0 0 1 0 0])
    expect(section_shade).to eq("none")
  end

  it "turns a job's bullets from gray to green only while the job is under the pointer" do
    visit "/"
    marker_colors = "[...document.querySelectorAll('#experience + .cv-section-body .cv-card')].map(c => getComputedStyle(c.querySelector('.cv-bullets li'), '::marker').color)"
    gray, green = "rgb(139, 155, 180)", "rgb(52, 211, 153)"

    expect(page.evaluate_script(marker_colors)).to all(eq(gray))

    move_mouse_to(all("#experience + .cv-section-body .cv-card")[1])

    expect(page.evaluate_script(marker_colors)).to eq([ gray, green, gray ])
  end

  it "leaves a gap between the path and the title of the highlighted section" do
    visit "/"
    sleep 0.6 # let the path finish appearing

    # From the end of the "/" to the title: the slash starts where the last
    # character box starts, and is as wide as any other path character (the
    # font is monospaced).
    gap = page.evaluate_script(<<~JS)
      (() => {
        const h = document.getElementById("summary"), title = document.createRange()
        title.selectNodeContents(h.lastChild)
        const chars = h.querySelectorAll(".cv-char")
        const slash = chars[chars.length - 1].getBoundingClientRect().left + chars[0].getBoundingClientRect().width
        return title.getBoundingClientRect().left - slash
      })()
    JS

    expect(gap).to be > 3
  end

  it "starts on Summary on a window almost as tall as the page" do
    cdp("Emulation.setDeviceMetricsOverride", width: 2560, height: 1440, deviceScaleFactor: 1, mobile: false)
    visit "/"

    expect_current("summary")
    expect(page).to have_css('section.is-highlighted[aria-labelledby="summary"]')

    scroll_to("document.documentElement.scrollHeight")
    expect_current("projects")
  ensure
    cdp("Emulation.clearDeviceMetricsOverride")
  end

  it "ignores a pointer resting over a section until the mouse moves" do
    visit "/"
    page.execute_script("document.querySelector('section[aria-labelledby=skills]').dispatchEvent(new MouseEvent('mouseenter'))")
    sleep 0.2

    expect(page).to have_css('section.is-highlighted[aria-labelledby="summary"]')

    move_mouse_to(find("section[aria-labelledby='skills'] h2"))
    expect(page).to have_css('section.is-highlighted[aria-labelledby="skills"]')
  end
end
