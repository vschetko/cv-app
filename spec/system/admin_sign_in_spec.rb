require "rails_helper"

RSpec.describe "Admin sign-in in the browser", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  around do |example|
    ActionController::Base.allow_forgery_protection = true
    example.run
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  before do
    create(:user)
    csp_violations
  end

  it "signs in and out with forgery protection on and no CSP violations" do
    visit "/admin"
    expect(page).to have_current_path("/admin/session/new")

    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_text("Signed in as owner@example.com")
    expect(page).to have_current_path("/admin")

    click_button "Sign out"
    expect(page).to have_current_path("/admin/session/new")
    expect(page).to have_button("Sign in")

    visit "/admin"
    expect(page).to have_current_path("/admin/session/new")

    expect(csp_violations).to be_empty
  end

  it "shows a wrong password's message without CSP violations" do
    visit "/admin/session/new"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "not the right password"
    click_button "Sign in"

    expect(page).to have_css('[role="alert"]', text: "Try another email address or password.")
    expect(csp_violations).to be_empty
  end
end
