require "rails_helper"

RSpec.describe "Print version (the CV PDF)", type: :system, js: true do
  # The browser is shared between specs, so the print emulation must not leak.
  def emulate_media(media)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: media)
  end

  after { emulate_media("") }

  it "prints the name without letter-spacing, so parsers keep the space in it" do
    visit "/"
    emulate_media("print")

    expect(page.evaluate_script("getComputedStyle(document.querySelector('h1')).letterSpacing")).to eq("normal")
  end

  it "shows the site's address in print only" do
    visit "/"
    site = "document.querySelector('.cv-contact li.print-only')"
    expect(page.evaluate_script("getComputedStyle(#{site}).display")).to eq("none")

    emulate_media("print")
    expect(page.evaluate_script("getComputedStyle(#{site}).display")).not_to eq("none")
    # Wraps onto a new line rather than running off the page.
    expect(page.evaluate_script("#{site}.getBoundingClientRect().right <= document.querySelector('.cv-contact').getBoundingClientRect().right")).to be(true)
  end

  it "leaves the Projects section out of print" do
    visit "/"
    emulate_media("print")

    expect(page.evaluate_script("getComputedStyle(document.querySelector('section[aria-labelledby=projects]')).display")).to eq("none")
  end

  it "prints the skill and language chips as plain text in the line" do
    visit "/"
    emulate_media("print")

    sleep 0.3 # let the colour transition from the screen styles finish

    # The chip leaves no box, and its text matches the line around it.
    %w[Ruby Polish].each do |text|
      style = page.evaluate_script(<<~JS)
        (() => {
          const chip = [...document.querySelectorAll(".cv-chip")].find((c) => c.textContent.startsWith("#{text}"))
          const own = getComputedStyle(chip), line = getComputedStyle(chip.closest("li"))
          return [own.display, own.color, own.fontSize === line.fontSize]
        })()
      JS
      expect(style).to eq([ "contents", "rgb(0, 0, 0)", true ])
    end
  end

  it "keeps a job's location on the company line, unlike on phones" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 2, mobile: true)
    visit "/"
    emulate_media("print")

    expect(page).to have_css("h3 .cv-muted", text: "Remote", style: { "display" => "inline" })
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end
end
