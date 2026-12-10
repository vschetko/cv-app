require "rails_helper"

RSpec.describe "Editing Education in the Admin area", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  def rows = all(".admin-row")

  before do
    create(:user)
    csp_violations
    visit "/admin/education"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "Education")
  end

  it "adds, edits and removes entries in one save, and the public page lists them newest first" do
    click_button "Add entry"
    within(rows.last) do
      fill_in "Degree (EN)", with: "PhD in Computer Science"
      fill_in "Degree (PL)", with: "Doktor informatyki"
      fill_in "School (EN)", with: "Wrocław University of Science and Technology"
      fill_in "Start year", with: "2016"
      fill_in "End year", with: "2020"
    end
    click_button "Add entry"
    within(rows.last) { fill_in "Degree (EN)", with: "Dropped before saving" }
    within(rows.last) { click_button "Remove" }
    within(rows.first) { fill_in "Degree (EN)", with: "MSc in Computer Science" }
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(page).to have_current_path("/admin/education")
    expect(all(".admin-row").map { _1.find_field("Degree (EN)").value }).to eq([ "PhD in Computer Science", "MSc in Computer Science" ])

    visit "/pl"
    expect(all("section[aria-labelledby=education] .cv-role").map { _1.text.squish }).to eq([
      "Doktor informatyki, Wrocław University of Science and Technology 2016 – 2020",
      "Magister informatyki, Doniecki Uniwersytet Narodowy 2011 – 2015"
    ])
    expect(csp_violations).to be_empty
  end

  it "removes a saved entry" do
    within(rows.first) { click_button "Remove" }
    expect(page).to have_no_css(".admin-row")
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(Education.count).to eq(0)
  end
end
