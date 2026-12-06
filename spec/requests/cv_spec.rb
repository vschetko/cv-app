require "rails_helper"

RSpec.describe "Base CV page", type: :request do
  def page = Capybara.string(response.body)

  it "shows the CV in English at /" do
    get "/"

    expect(response).to have_http_status(:ok)
    expect(page).to have_css("html[lang=en]")
    expect(page).to have_css("h1", text: "Valerii Shchetko", count: 1)
    expect(page).to have_css("h2", text: "Experience")
    expect(page).to have_text("Jun 2025 – Present")
  end

  it "shows the CV in Polish at /pl" do
    get "/pl"

    expect(response).to have_http_status(:ok)
    expect(page).to have_css("html[lang=pl]")
    expect(page).to have_css("h2", text: "Doświadczenie")
    expect(page).to have_text("cze 2025 – obecnie")
  end

  it "sends /en to / for good, so English has one address" do
    get "/en"

    expect(response).to have_http_status(:moved_permanently)
    expect(response).to redirect_to("/")
  end

  it "has no page for other locales" do
    get "/de"

    expect(response).to have_http_status(:not_found)
  end

  it "shows sections in the agreed order" do
    get "/"

    expect(page.all("h2").map(&:text)).to eq(%w[Summary Skills Experience Education Languages])
  end

  it "links each language version to the other, as a flag named in text" do
    get "/"
    expect(page).to have_link("Polski", href: "/pl")
    expect(page).to have_css('a.cv-language[href="/pl"] svg.cv-flag[aria-hidden="true"] + .cv-language-code', text: "PL")

    get "/pl"
    expect(page).to have_link("English", href: "/")
    expect(page).to have_css('a.cv-language[href="/"] svg.cv-flag[aria-hidden="true"] + .cv-language-code', text: "EN")
  end

  it "keeps the email address out of the HTML as one string" do
    get "/"

    expect(response.body).not_to include("val@shchetkov.dev")
    expect(page).to have_css('a[data-controller="email"][data-email-user-value="val"][data-email-domain-value="shchetkov.dev"]')
  end

  it "links the contact icons, with text for screen readers and print" do
    get "/"

    expect(page).to have_css('a[data-controller="email"] svg.cv-icon-envelope[aria-hidden="true"]')
    expect(page).to have_css("a[title='Email'] .cv-contact-text")
    expect(page).to have_link("LinkedIn: linkedin.com/in/valeriy-shchetko", href: "https://www.linkedin.com/in/valeriy-shchetko/")
    expect(page).to have_css('a[href="https://www.linkedin.com/in/valeriy-shchetko/"] svg.cv-icon-linkedin')
  end

  it "ends with a footer" do
    get "/"
    expect(page).to have_css("footer", text: "© #{Date.current.year} Valerii Shchetko · Built with Ruby on Rails")

    get "/pl"
    expect(page).to have_css("footer", text: "Strona zbudowana w Ruby on Rails")
  end

  it "has the recruitment consent line on the Polish page only, for print" do
    get "/pl"
    expect(page).to have_css(".cv-consent.print-only", text: "RODO", visible: :all)

    get "/"
    expect(page).to have_no_css(".cv-consent", visible: :all)
  end

  describe "tags for search engines and link previews" do
    it "lets the page be indexed, with its own title and description per language" do
      get "/"
      expect(page).to have_no_css('meta[name="robots"]', visible: :all)
      expect(page).to have_title("Valerii Shchetko – Product Engineer · Ruby on Rails, full-stack")
      english_description = page.find('meta[name="description"]', visible: :all)[:content]

      get "/pl"
      polish_description = page.find('meta[name="description"]', visible: :all)[:content]

      expect([ english_description, polish_description ]).to all(be_present)
      expect(polish_description).not_to eq(english_description)
    end

    it "lists both language versions and x-default with absolute URLs, the same on both pages" do
      sets = [ "/", "/pl" ].map do |path|
        get path
        page.all('link[rel="alternate"][hreflang]', visible: :all).to_h { |link| [ link[:hreflang], link[:href] ] }
      end

      expect(sets.uniq.size).to eq(1)
      expect(sets.first).to eq(
        "en" => "http://www.example.com/",
        "pl" => "http://www.example.com/pl",
        "x-default" => "http://www.example.com/"
      )
    end

    it "points the canonical URL at the page itself" do
      get "/pl"

      expect(page).to have_css('link[rel="canonical"][href="http://www.example.com/pl"]', visible: :all)
    end

    it "has the Open Graph tags a profile needs" do
      get "/pl"

      og = page.all("meta[property]", visible: :all).to_h { |meta| [ meta[:property], meta[:content] ] }
      expect(og).to include(
        "og:type" => "profile",
        "og:url" => "http://www.example.com/pl",
        "og:locale" => "pl_PL",
        "profile:first_name" => "Valerii",
        "profile:last_name" => "Shchetko"
      )
      expect(og["og:image"]).to match(%r{\Ahttp://www\.example\.com/assets/og-image-\w+\.jpg\z})
      expect(og["og:title"]).to be_present
    end

    it "describes the owner as a Person on a ProfilePage" do
      get "/"

      script = page.find('script[type="application/ld+json"]', visible: :all)
      data = JSON.parse(script.text(:all))

      expect(data).to include("@context" => "https://schema.org", "@type" => "ProfilePage")
      expect(data["mainEntity"]).to include(
        "@type" => "Person",
        "name" => "Valerii Shchetko",
        "sameAs" => [ "https://www.linkedin.com/in/valeriy-shchetko/" ]
      )
      expect(data["mainEntity"]["image"]).to match(%r{/assets/profile-\w+\.jpg\z})
    end
  end
end
