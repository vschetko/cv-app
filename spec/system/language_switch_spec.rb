require "rails_helper"

RSpec.describe "Language switch", type: :system, js: true do
  def scroll_to_section(id)
    page.execute_script("window.scrollTo({ top: document.getElementById('#{id}').getBoundingClientRect().top + window.scrollY - 10, behavior: 'instant' })")
  end

  it "opens the other language at the section being read" do
    visit "/"
    expect(page).to have_css('.cv-language a[href="/pl"]')

    scroll_to_section("experience")
    expect(page).to have_css('.cv-language a[href="/pl#experience"]')

    find(".cv-language a").click
    expect(page).to have_css("html[lang='pl']", visible: :all)
    expect(page.evaluate_script("location.hash")).to eq("#experience")
    expect(page.evaluate_script("Math.abs(document.getElementById('experience').getBoundingClientRect().top) < 120")).to be(true)
    # Opened at a section, the page's own switch points back to it.
    expect(page).to have_css('.cv-language a[href="/#experience"]')
  end

  it "opens the other language at the section being read from the footer too" do
    visit "/"
    scroll_to_section("experience")

    expect(page).to have_css('.cv-footer-pickers a[href="/pl#experience"]', text: "Wersja polska")
  end

  it "links to the top of the page from the first section" do
    visit "/pl"
    scroll_to_section("experience")
    expect(page).to have_css('.cv-language a[href="/#experience"]')

    page.execute_script("window.scrollTo({ top: 0, behavior: 'instant' })")
    expect(page).to have_css('.cv-language a[href="/"]')
  end
end
