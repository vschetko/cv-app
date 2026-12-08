require "rails_helper"

RSpec.describe "Admin sign-in", type: :request do
  let!(:owner) { create(:user) }

  def page = Capybara.string(response.body)

  def sign_in(email_address: owner.email_address, password: "correct horse battery staple")
    post "/admin/session", params: { email_address: email_address, password: password }
  end

  it "sends a visitor without a session to the login page" do
    get "/admin"

    expect(response).to redirect_to("/admin/session/new")
  end

  it "shows the login form in the Admin area's own layout" do
    get "/admin/session/new"

    expect(response).to have_http_status(:ok)
    expect(page).to have_css("html[lang=en]")
    expect(page).to have_css('meta[name="robots"][content="noindex"]', visible: :all)
    expect(page).to have_field("Email address")
    expect(page).to have_field("Password")
    expect(page).to have_button("Sign in")
    expect(page).to have_no_css("aside")
    expect(page).to have_no_link("Forgot password?")
  end

  it "signs the Owner in and lands on /admin" do
    sign_in

    expect(response).to redirect_to("/admin")
    follow_redirect!
    expect(page).to have_text("Signed in as owner@example.com")
    expect(page).to have_button("Sign out")
  end

  it "returns the Owner to the admin page they were trying to reach" do
    get "/admin?from=bookmark"
    sign_in

    expect(response).to redirect_to("/admin?from=bookmark")
  end

  it "accepts the email address in any case and with spaces around it" do
    sign_in(email_address: "  Owner@Example.COM ")

    expect(response).to redirect_to("/admin")
  end

  it "keeps the login cookie on the whole site, HttpOnly and SameSite=Lax" do
    sign_in

    cookie = Array(response.headers["Set-Cookie"]).join("\n").lines.find { _1.start_with?("session_id=") }
    expect(cookie).to include("path=/;").or end_with("path=/")
    expect(cookie).to match(/httponly/i)
    expect(cookie).to match(/samesite=lax/i)
  end

  it "refuses a wrong password" do
    sign_in(password: "not the right password")

    expect(response).to redirect_to("/admin/session/new")
    follow_redirect!
    expect(page).to have_css('[role="alert"]', text: "Try another email address or password.")

    get "/admin"
    expect(response).to redirect_to("/admin/session/new")
  end

  it "refuses an unknown email address" do
    sign_in(email_address: "someone@example.com")

    expect(response).to redirect_to("/admin/session/new")
    expect(Session.count).to eq(0)
  end

  it "ends the session on sign-out and returns to the login page" do
    sign_in
    expect(Session.count).to eq(1)

    delete "/admin/session"

    expect(response).to redirect_to("/admin/session/new")
    expect(response).to have_http_status(:see_other)
    expect(Session.count).to eq(0)

    get "/admin"
    expect(response).to redirect_to("/admin/session/new")
  end

  it "records where the session was started from" do
    sign_in

    expect(Session.last).to have_attributes(user: owner, ip_address: "127.0.0.1")
  end

  context "after 10 attempts within 3 minutes" do
    include ActiveSupport::Testing::TimeHelpers

    let(:store) { ActiveSupport::Cache::MemoryStore.new }

    before do
      allow(Admin::SessionsController.cache_store).to receive(:increment) { |*args, **options| store.increment(*args, **options) }
      10.times { sign_in(password: "not the right password") }
    end

    it "turns away even the right password" do
      sign_in

      expect(response).to redirect_to("/admin/session/new")
      follow_redirect!
      expect(page).to have_css('[role="alert"]', text: "Try again later.")
      expect(Session.count).to eq(0)
    end

    it "lets the Owner try again once the 3 minutes are over" do
      travel 3.minutes + 1.second do
        sign_in
      end

      expect(response).to redirect_to("/admin")
    end
  end

  it "has no password reset or sign-up" do
    paths = Rails.application.routes.routes.map { _1.path.spec.to_s }

    expect(paths.grep(/password|registration|sign_?up|users/)).to be_empty
    %w[/passwords/new /admin/passwords/new /admin/registration/new /admin/users/new /users/new].each do |path|
      get path
      expect(response).to have_http_status(:not_found), "#{path} answered #{response.status}"
    end
  end
end
