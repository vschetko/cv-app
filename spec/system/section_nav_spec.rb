require "rails_helper"

RSpec.describe "Section navigation", type: :system, js: true do
  def scroll_to_heading(id)
    page.execute_script("window.scrollTo({ top: document.getElementById('#{id}').offsetTop - 10, behavior: 'instant' })")
  end

  def current_link
    find(".cv-nav a[aria-current]")
  end

  it "marks the link of the section being read as the page scrolls" do
    visit "/"
    expect(current_link[:href]).to end_with("#summary")

    scroll_to_heading("experience")
    expect(page).to have_css('.cv-nav a[aria-current="location"][href="#experience"]')
    expect(page).to have_css(".cv-nav a[aria-current]", count: 1)

    scroll_to_heading("skills")
    expect(page).to have_css('.cv-nav a[aria-current="location"][href="#skills"]')
  end

  it "keeps a clicked link marked even when its section can't reach the top" do
    visit "/"
    click_link "Education"

    expect(page).to have_css('.cv-nav a[aria-current="location"][href="#education"]')
  end
end
