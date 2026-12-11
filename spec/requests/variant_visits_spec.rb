require "rails_helper"

RSpec.describe "Visits to a Variant", type: :request do
  let(:variant) { create(:variant) }
  let(:browser) { "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Safari/537.36" }

  before do
    CvPdf.path("pl", variant).dirname.mkpath
    [ nil, variant ].product(%w[en pl]).each { |owner, locale| CvPdf.path(locale, owner).write("%PDF-#{locale}") }
  end

  def open_variant(path = "/", headers: {}, **params)
    get path, params: { for: variant.link_param, **params }, headers: { "User-Agent" => browser, **headers }
  end

  it "records a page view and a CV PDF download with the locale, and nothing else" do
    open_variant
    open_variant("/pl")
    open_variant("/pl/cv.pdf", r: "0123456789abcdef")

    expect(response).to have_http_status(:ok)
    expect(variant.visits.order(:id).pluck(:locale, :pdf)).to eq([ [ "en", false ], [ "pl", false ], [ "pl", true ] ])
    expect(variant.visits.first.attributes.keys).to contain_exactly("id", "variant_id", "locale", "pdf", "created_at")
    expect(response.headers).not_to have_key("Set-Cookie")
  end

  it "sets no cookie on the Variant page" do
    open_variant

    expect(response.headers).not_to have_key("Set-Cookie")
  end

  it "records nothing for the signed-in Owner" do
    owner = create(:user)
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }

    open_variant
    open_variant("/cv.pdf")

    expect(response).to have_http_status(:ok)
    expect(VariantVisit.count).to eq(0)
  end

  it "records nothing for the PDF renderer" do
    get "/", params: { for: variant.link_param }, headers: { "User-Agent" => browser }, env: { "cv_pdf.renderer" => true }

    expect(response).to have_http_status(:ok)
    expect(VariantVisit.count).to eq(0)
  end

  it "records nothing for HEAD requests" do
    head "/", params: { for: variant.link_param }, headers: { "User-Agent" => browser }
    head "/cv.pdf", params: { for: variant.link_param }, headers: { "User-Agent" => browser }

    expect(response).to have_http_status(:ok)
    expect(VariantVisit.count).to eq(0)
  end

  it "records nothing for prefetches" do
    open_variant(headers: { "Sec-Purpose" => "prefetch;prerender" })
    open_variant(headers: { "X-Sec-Purpose" => "prefetch" })

    expect(response).to have_http_status(:ok)
    expect(VariantVisit.count).to eq(0)
  end

  it "records nothing for link-preview bots and a blank user agent" do
    [ "Slackbot-LinkExpanding 1.0 (+https://api.slack.com/robots)", "facebookexternalhit/1.1", "WhatsApp/2.23",
      "TelegramBot (like TwitterBot)", "Mozilla/5.0 (compatible; Discordbot/2.0)", "Googlebot/2.1", "LinkedInBot/1.0",
      "SkypeUriPreview Preview/0.5", "Embedly/0.2",
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) HeadlessChrome/140.0 Safari/537.36", "", nil ].each do |agent|
      get "/", params: { for: variant.link_param }, headers: { "User-Agent" => agent }
      expect(response).to have_http_status(:ok)
    end

    expect(VariantVisit.count).to eq(0)
  end

  it "counts a phone whose model name contains \"bot\"" do
    open_variant(headers: { "User-Agent" => "Mozilla/5.0 (Linux; Android 13; CUBOT_X30) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0 Mobile Safari/537.36" })

    expect(variant.visits.count).to eq(1)
  end

  it "records nothing for an unknown link or the Base CV" do
    get "/", params: { for: "acme-corp-#{"x" * 24}" }, headers: { "User-Agent" => browser }
    get "/", headers: { "User-Agent" => browser }
    get "/cv.pdf", headers: { "User-Agent" => browser }

    expect(response).to have_http_status(:ok)
    expect(VariantVisit.count).to eq(0)
  end

  it "records nothing when the CV PDF isn't there" do
    CvPdf.path("en", variant).delete

    open_variant("/cv.pdf")

    expect(response).to have_http_status(:not_found)
    expect(VariantVisit.count).to eq(0)
  end

  it "still answers when a Visit can't be written, and reports the error" do
    error = ActiveRecord::StatementInvalid.new("database is locked")
    allow(VariantVisit).to receive(:create!).and_raise(error)
    allow(Sentry).to receive(:capture_exception)

    open_variant
    expect(response).to have_http_status(:ok)
    open_variant("/cv.pdf")
    expect(response).to have_http_status(:ok)
    expect(response.body).to eq("%PDF-en")

    expect(Sentry).to have_received(:capture_exception).with(error).twice
  end
end
