require "rails_helper"

RSpec.describe "Editing the Profile in the Admin area", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  def link_rows = all(".admin-link")

  before do
    create(:user)
    csp_violations
    visit "/admin/profile"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "Profile")
  end

  it "edits the text and the Links, and the public page shows them" do
    fill_in "Headline (EN)", with: "Staff Engineer"
    fill_in "Headline (PL)", with: ""
    choose "Open to offers"

    within(link_rows.last) { click_button "Move up" }
    within(link_rows.last) { click_button "Remove" }
    click_button "Add link"
    within(link_rows.last) do
      fill_in "Label", with: "Blog"
      fill_in "URL", with: "https://blog.example.com/"
      fill_in "Display text", with: "blog.example.com"
    end
    within(link_rows.last) { click_button "Move up" }
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(page).to have_current_path("/admin/profile")
    expect(Profile.instance.links.map(&:label)).to eq(%w[Blog GitHub])

    visit "/pl"
    expect(page).to have_css(".cv-headline", text: "Staff Engineer")
    expect(page).to have_css(".cv-availability", exact_text: "Rozważam nowe oferty")
    expect(all(".cv-contact .cv-contact-link[rel=me]").map { _1[:href] }).to eq(%w[https://blog.example.com/ https://github.com/vschetko])
    expect(find("a[href='https://blog.example.com/']").rect.width).to be > 50
    expect(csp_violations).to be_empty
  end

  it "drops a Link added and removed before saving" do
    click_button "Add link"
    within(link_rows.last) { click_button "Remove" }
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(Profile.instance.links.count).to eq(2)
  end
end
