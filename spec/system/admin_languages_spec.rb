require "rails_helper"

RSpec.describe "Editing Languages in the Admin area", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  def rows = all(".admin-row")
  def names = rows.map { _1.find_field("Name (EN)").value }

  before do
    create(:user)
    csp_violations
    visit "/admin/languages"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "Languages")
  end

  it "adds, edits, reorders and removes Languages in one save, and the public page shows them in that order" do
    click_button "Add language"
    within(rows.last) do
      fill_in "Name (EN)", with: "German"
      fill_in "Name (PL)", with: "niemiecki"
      select "A2", from: "Level"
      click_button "Move up"
      click_button "Move up"
    end
    click_button "Add language"
    within(rows.last) { fill_in "Name (EN)", with: "Dropped before saving" }
    within(rows.last) { click_button "Remove" }
    within(rows.first) do
      select "C2", from: "Level"
      click_button "Move down"
    end
    within(rows.last) { click_button "Remove" }
    expect(names).to eq(%w[Polish English German Ukrainian])
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(page).to have_current_path("/admin/languages")
    expect(names).to eq(%w[Polish English German Ukrainian])

    visit "/pl"
    expect(all("section[aria-labelledby=languages] .cv-chip").map(&:text))
      .to eq([ "polski: B2", "angielski: C2", "niemiecki: A2", "ukraiński: ojczysty" ])
    expect(csp_violations).to be_empty
  end
end
