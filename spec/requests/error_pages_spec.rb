require "rails_helper"

RSpec.describe "Error pages", type: :request do
  around do |example|
    env_config = Rails.application.env_config
    saved = env_config.slice("action_dispatch.show_exceptions", "action_dispatch.show_detailed_exceptions")
    env_config.merge!("action_dispatch.show_exceptions" => :all, "action_dispatch.show_detailed_exceptions" => false)
    example.run
  ensure
    env_config.merge!(saved)
  end

  let(:page) { Capybara.string(response.body) }

  describe "an unknown address" do
    it "gives the 404 page in English" do
      get "/no-such-page"

      expect(response).to have_http_status(:not_found)
      expect(response.media_type).to eq("text/html")
      expect(page).to have_css("html[lang=en]")
      expect(page).to have_css("h1", text: "Sorry, looks like I don't have what you're looking for.")
      expect(page).to have_link("Back to the CV", href: "/")
    end

    %w[/pl/no-such-page /pl/cv.pdf/more].each do |path|
      it "gives the 404 page in Polish under #{path}" do
        get path

        expect(response).to have_http_status(:not_found)
        expect(page).to have_css("html[lang=pl]")
        expect(page).to have_css("h1", text: "Przepraszam, wygląda na to, że nie mam tego, czego szukasz.")
        expect(page).to have_link("Wróć do CV", href: "/pl")
      end
    end

    it "speaks English for an address that only starts with pl" do
      get "/plan"

      expect(page).to have_css("html[lang=en]")
    end

    it "gives the 404 page in English under the Admin area" do
      get "/admin/no-such-page"

      expect(response).to have_http_status(:not_found)
      expect(page).to have_css("html[lang=en]")
      expect(page).to have_link("Back to the CV", href: "/")
    end

    it "gives the signed-in Owner the 404 page for a missing record" do
      owner = create(:user)
      post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }

      get "/admin/experiences/0"

      expect(response).to have_http_status(:not_found)
      expect(page).to have_css("h1", text: "Sorry, looks like I don't have what you're looking for.")
    end

    %w[/404 /418].each do |path|
      it "answers #{path} itself with the 404 page" do
        get path

        expect(response).to have_http_status(:not_found)
        expect(page).to have_css("h1", text: "Sorry, looks like I don't have what you're looking for.")
      end
    end

    it "shows the Owner's name with the mark, and no sidebar or switches" do
      get "/no-such-page"

      expect(page).to have_css(".cv-error-owner img[src='/icon.svg']")
      expect(page).to have_css(".cv-error-owner", text: Profile.instance.name)
      expect(page).to have_no_css(".cv-sidebar, .cv-pickers, .cv-theme")
    end

    it "shows the mark alone when there is no Profile yet" do
      Profile.destroy_all

      get "/no-such-page"

      expect(response).to have_http_status(:not_found)
      expect(page).to have_css(".cv-error-owner img")
      expect(page.find(".cv-error-owner").text.strip).to be_empty
    end

    it "still gives the 404 page when the database fails" do
      allow(Profile).to receive(:first).and_raise(ActiveRecord::StatementInvalid)

      get "/no-such-page"

      expect(response).to have_http_status(:not_found)
      expect(page).to have_css("h1", text: "Sorry, looks like I don't have what you're looking for.")
    end

    it "gives a JSON request the status with an empty body" do
      get "/no-such-page", headers: { "Accept" => "application/json" }

      expect(response).to have_http_status(:not_found)
      expect(response.body).to be_empty
    end

    it "gives an address with a non-HTML extension the status with an empty body" do
      get "/no-such-page.json"

      expect(response).to have_http_status(:not_found)
      expect(response.body).to be_empty
    end
  end

  describe "the shared page" do
    it "answers a malformed request with 400" do
      get "/?q=%"

      expect(response).to have_http_status(:bad_request)
      expect(page).to have_css("h1", text: "Sorry, that request couldn't be handled.")
      expect(page).to have_link("Back to the CV", href: "/")
    end

    it "answers a malformed request body with 400" do
      post "/admin/session", params: "{", headers: { "Content-Type" => "application/json" }

      expect(response).to have_http_status(:bad_request)
      expect(page).to have_css("h1", text: "Sorry, that request couldn't be handled.")
    end

    it "answers an unknown format with 406" do
      allow(BaseCv).to receive(:load).and_raise(ActionController::UnknownFormat)

      get "/pl"

      expect(response).to have_http_status(:not_acceptable)
      expect(page).to have_css("html[lang=pl]")
      expect(page).to have_css("h1", text: "Przepraszam, nie udało się obsłużyć tego żądania.")
    end

    it "answers a format the CV doesn't have with 406 and an empty body" do
      get "/pl", headers: { "Accept" => "text/csv" }

      expect(response).to have_http_status(:not_acceptable)
      expect(response.body).to be_empty
    end

    context "with forgery protection on, as in production" do
      around do |example|
        ActionController::Base.allow_forgery_protection = true
        example.run
      ensure
        ActionController::Base.allow_forgery_protection = false
      end

      it "answers a failed CSRF check with 422" do
        post "/admin/session", params: { email_address: "owner@example.com", password: "secret" }

        expect(response).to have_http_status(:unprocessable_content)
        expect(page).to have_css("h1", text: "Sorry, that request couldn't be handled.")
        expect(response.headers["Set-Cookie"]).to be_blank
      end
    end
  end

  it "carries the CSP header with the theme script's nonce" do
    get "/no-such-page"

    nonce = response.headers["Content-Security-Policy"][/script-src [^;]*'nonce-([^']+)'/, 1]
    script = page.find("head script:not([type])", visible: :all, text: "localStorage")

    expect(nonce).to be_present
    expect(script[:nonce]).to eq(nonce)
  end

  it "serves the static 500.html for a raised exception" do
    allow(BaseCv).to receive(:load).and_raise("boom")

    get "/"

    expect(response).to have_http_status(:internal_server_error)
    expect(response.body).to eq(Rails.public_path.join("500.html").read)
  end

  it "gives the static 500.html the site's security headers and a policy for its inline styles" do
    allow(BaseCv).to receive(:load).and_raise("boom")

    get "/"

    expect(response.headers["X-Frame-Options"]).to eq("DENY")
    expect(response.headers["X-Content-Type-Options"]).to eq("nosniff")
    expect(response.headers["Permissions-Policy"]).to eq(Rails.application.config.action_dispatch.default_headers["Permissions-Policy"])
    expect(response.headers["Content-Security-Policy"]).to eq(
      "default-src 'none'; style-src 'unsafe-inline'; img-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
    )
    expect(response.media_type).to eq("text/html")
  end

  it "has a static 500.html in English and Polish that needs no script" do
    page = Capybara.string(Rails.public_path.join("500.html").read)

    expect(page).to have_css("h1", text: "Sorry, something went wrong on my side.")
    expect(page).to have_css("[lang=pl]", text: "Przepraszam, coś poszło nie tak po mojej stronie.")
    expect(page).to have_link("Back to the CV", href: "/")
    expect(page).to have_link("Wróć do CV", href: "/pl")
    expect(page).to have_no_css("script", visible: :all)
  end

  %w[/400.html /404.html /422.html].each do |path|
    it "no longer has a static #{path}" do
      expect(Rails.public_path.join(path.delete_prefix("/"))).not_to exist
    end
  end
end
