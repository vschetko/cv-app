require "rails_helper"

RSpec.describe "Hardening", type: :request do
  %w[/.env /.envrc /index.php].each do |path|
    it "answers #{path} with 404" do
      get path

      expect(response).to have_http_status(:not_found)
    end
  end

  %w[/ /pl /sitemap.xml].each do |path|
    it "still answers #{path}" do
      get path

      expect(response).to have_http_status(:ok)
    end
  end

  context "with the CV PDFs rendered" do
    let(:directory) { Pathname(Dir.mktmpdir) }

    before do
      stub_const("CvPdf::DIRECTORY", directory)
      %w[en pl].each { |locale| directory.join("#{locale}.pdf").write("%PDF") }
    end

    after { FileUtils.remove_entry(directory) }

    %w[/cv.pdf /pl/cv.pdf].each do |path|
      it "still answers #{path}" do
        get path

        expect(response).to have_http_status(:ok)
      end
    end
  end

  %w[/ /pl].each do |path|
    describe "GET #{path}" do
      before { get path }

      it "enforces the Content Security Policy" do
        policy = response.headers["Content-Security-Policy"]

        expect(response.headers).not_to have_key("Content-Security-Policy-Report-Only")
        expect(policy).to include("default-src 'self'")
        expect(policy).to match(/script-src 'self' 'nonce-[^']+'/)
        expect(policy).to match(/style-src 'self' 'nonce-[^']+'/)
        expect(policy).to include("style-src-attr 'unsafe-inline'")
        expect(policy).to include("img-src 'self' data:")
        expect(policy).to include("font-src 'self'")
        expect(policy).to include("object-src 'none'")
        expect(policy).to include("base-uri 'self'")
        expect(policy).to include("form-action 'self'")
        expect(policy).to include("frame-ancestors 'none'")
      end

      it "gives the theme script the header's nonce" do
        nonce = response.headers["Content-Security-Policy"][/script-src [^;]*'nonce-([^']+)'/, 1]
        script = Capybara.string(response.body).find("head script:not([type])", visible: :all, text: "localStorage")

        expect(script[:nonce]).to eq(nonce)
      end

      it "turns off powerful browser features and framing" do
        expect(response.headers["Permissions-Policy"]).to eq("camera=(), microphone=(), geolocation=(), payment=(), usb=()")
        expect(response.headers["X-Frame-Options"]).to eq("DENY")
      end
    end
  end

  describe "with forgery protection on, as in production" do
    around do |example|
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    %w[/ /pl].each do |path|
      it "creates no session cookie on #{path}" do
        get path

        expect(response.headers["Set-Cookie"]).to be_blank
      end
    end
  end

  it "uses a new nonce for every request" do
    nonces = 2.times.map do
      get "/"
      response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
    end

    expect(nonces.uniq.size).to eq(2)
  end
end
