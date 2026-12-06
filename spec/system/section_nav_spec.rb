require "rails_helper"

RSpec.describe "Section navigation", type: :system, js: true do
  def scroll_to(top)
    page.execute_script("window.scrollTo({ top: #{top}, behavior: 'instant' })")
  end

  def heading_top(id)
    page.evaluate_script("document.getElementById('#{id}').offsetTop")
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

    expect_current("languages")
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
end
