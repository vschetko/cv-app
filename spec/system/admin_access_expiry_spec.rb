require "rails_helper"

RSpec.describe "Admin area when Cloudflare Access has expired", type: :system, js: true do
  before do
    create(:user)
    visit "/admin/session/new"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_text("Signed in as owner@example.com")
  end

  it "reloads the page when a form submission is redirected to another origin" do
    other_origin = "http://localhost:#{Capybara.current_session.server.port}/admin/session/new"
    allow_any_instance_of(Admin::SessionsController).to receive(:destroy) do |controller|
      controller.redirect_to other_origin, allow_other_host: true, status: :see_other
    end
    page.execute_script("document.body.dataset.beforeReload = 'true'")

    click_button "Sign out"

    expect(page).to have_no_css("body[data-before-reload]")
    expect(page).to have_current_path("/admin")
    expect(page).to have_text("Signed in as owner@example.com")
  end
end
