require "rails_helper"

RSpec.describe "Editing Experience in the Admin area", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  def roles = all("[data-nested-rows-target=row]", text: "Role")
  def bullets = all("[data-nested-rows-target=row]", text: "Bullet")
  def set_month(field, value) = field.execute_script("this.value = arguments[0]", value)

  before do
    create(:user)
    csp_violations
    visit "/admin/experiences"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "Experience")
  end

  it "adds an Experience with a current Role and bullets, and the CV shows it first" do
    fill_in "Company", with: "Babbage & Co"
    fill_in "Location (EN)", with: "London"
    fill_in "Location (PL)", with: "Londyn"
    click_button "Add Experience"
    expect(page).to have_css(".admin-flash-notice", text: "Added Babbage & Co")

    click_button "Add Role"
    within(roles.last) do
      fill_in "Title", with: "Staff Engineer"
      set_month(find_field("Start month"), "2027-01")
    end
    click_button "Add bullet"
    within(bullets.last) { fill_in "Text (EN)", with: "Second bullet." }
    click_button "Add bullet"
    within(bullets.last) do
      fill_in "Text (EN)", with: "First bullet."
      fill_in "Text (PL)", with: "Pierwszy punkt."
      click_button "Move up"
    end
    click_button "Add bullet"
    within(bullets.last) { click_button "Remove" }
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(page).to have_no_text("No Roles")
    experience = Experience.find_by!(company: "Babbage & Co")
    expect(experience.roles.map { [ _1.title, _1.start_on, _1.end_on ] }).to eq([ [ "Staff Engineer", Date.new(2027, 1), nil ] ])
    expect(experience.bullets.map(&:text_en)).to eq([ "First bullet.", "Second bullet." ])

    visit "/pl"
    card = first("section[aria-labelledby=experience] article.cv-card")
    expect(card).to have_css("h3", text: "Babbage & Co · Londyn")
    expect(card).to have_css(".cv-role-title", text: "Staff Engineer")
    expect(card).to have_css(".cv-period", text: "sty 2027 – obecnie")
    expect(card.all(".cv-bullets li").map(&:text)).to eq([ "Pierwszy punkt.", "Second bullet." ])
    expect(csp_violations).to be_empty
  end

  it "removes a Role and reorders the bullets of an imported Experience" do
    click_link "Flyforsinkelse.dk"
    expect(page).to have_css("h1", text: "Flyforsinkelse.dk")
    first_text = bullets.first.find_field("Text (EN)").value

    within(roles.last) { click_button "Remove" }
    within(bullets.first) { click_button "Move down" }
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    experience = Experience.find_by!(company: "Flyforsinkelse.dk")
    expect(experience.roles.map(&:title)).to eq([ "Full-stack Developer", "Ruby on Rails Developer" ])
    expect(experience.bullets.second.text_en).to eq(first_text)
    expect(csp_violations).to be_empty
  end

  it "deletes an Experience after asking" do
    item = find(".admin-list-item", text: "Codica")
    dismiss_confirm { item.click_button "Delete" }
    expect(Experience.where(company: "Codica")).to exist

    accept_confirm("Delete Codica with its Roles and bullets?") { item.click_button "Delete" }
    expect(page).to have_css(".admin-flash-notice", text: "Deleted Codica")
    expect(page).to have_no_css(".admin-list-item", text: "Codica")
    expect(csp_violations).to be_empty
  end
end
