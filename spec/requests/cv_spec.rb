require "rails_helper"

RSpec.describe "Base CV page", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  def page = Capybara.string(response.body)

  # Opera for Android numbers its versions apart from its Chromium engine,
  # which Rails' modern-browser check rejected with 406 (#42).
  {
    "Opera for Android" => "Mozilla/5.0 (Linux; Android 14; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Mobile Safari/537.36 OPR/90.0.0.0",
    "an old Safari" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 Safari/605.1.15",
    "Internet Explorer 11" => "Mozilla/5.0 (Windows NT 10.0; Trident/7.0; rv:11.0) like Gecko"
  }.each do |browser, user_agent|
    it "serves the CV to #{browser}" do
      get "/", headers: { "User-Agent" => user_agent }
      expect(response).to have_http_status(:ok)

      get "/pl", headers: { "User-Agent" => user_agent }
      expect(response).to have_http_status(:ok)
    end
  end

  it "shows the CV in English at /" do
    get "/"

    expect(response).to have_http_status(:ok)
    expect(page).to have_css("html[lang=en]")
    expect(page).to have_css("h1", text: "Valerii Shchetko", count: 1)
    expect(page).to have_css("h2", text: "Experience")
    expect(page).to have_text("Jun 2023 – Dec 2026")
    expect(page).to have_no_text("Present")
  end

  it "shows the CV in Polish at /pl" do
    get "/pl"

    expect(response).to have_http_status(:ok)
    expect(page).to have_css("html[lang=pl]")
    expect(page).to have_css("h2", text: "Doświadczenie")
    expect(page).to have_text("cze 2023 – gru 2026")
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

  it "sends skills and languages as plain text, since reader modes and parsers drop buttons" do
    get "/"

    expect(page).to have_no_css("main button")
    expect(page).to have_no_css(".cv-chip[role]")
    expect(page).to have_css("li > span.cv-chip", text: "PostgreSQL")
    expect(page).to have_css("li > span.cv-chip", text: "Polish: B2")
  end

  it "shows sections in the agreed order" do
    get "/"

    expect(page.all("h2").map(&:text)).to eq(%w[Summary Skills Experience Education Languages Projects])
  end

  it "leaves out a section with nothing in it, and its link, in both languages" do
    Experience.destroy_all

    %w[/ /pl].each do |path|
      get path

      expect(page).to have_no_css("section[aria-labelledby=experience]")
      expect(page).to have_no_css(".cv-nav a[href='#experience']")
      expect(page).to have_css(".cv-nav a[href='#education']")
    end
  end

  it "offers the languages as EN | PL, the page's own marked and the other a link, each named in full" do
    get "/"
    expect(page.all("nav.cv-language[aria-label='Language'] [aria-hidden='true']").map { _1.text.strip }).to eq(%w[EN | PL])
    expect(page).to have_css('nav.cv-language span.cv-language-option[aria-current="true"][lang="en"]', text: "English")
    expect(page).to have_link("Polski", href: "/pl")
    expect(page).to have_css('nav.cv-language a.cv-language-option[hreflang="pl"] [aria-hidden="true"]', text: "PL")
    expect(page).to have_no_css("svg.cv-flag")

    get "/pl"
    expect(page).to have_css("nav.cv-language[aria-label='Język']")
    expect(page).to have_css('span.cv-language-option[aria-current="true"][lang="pl"]', text: "Polski")
    expect(page).to have_link("English", href: "/")
  end

  it "sets the theme before the first paint and offers a day/night switch" do
    get "/"

    expect(response.body).to match(%r{<head>.*localStorage\.getItem\("theme"\).*</head>}m)
    expect(response.body).to include('<meta name="color-scheme" content="light dark">')
    expect(page).to have_css('.cv-pickers .cv-language + button.cv-theme[hidden]', visible: :all)
    expect(page).to have_css('.cv-theme[aria-label="Theme: dark. Switch to light theme"]', visible: :all)
  end

  it "keeps the email address out of the HTML as one string" do
    get "/"

    expect(response.body).not_to include("val@shchetkov.dev")
    expect(page).to have_css("noscript", text: "Email: val (at) shchetkov.dev", visible: :all)
    expect(page).to have_css('a[data-controller="email"][data-email-user-value="val"][data-email-domain-value="shchetkov.dev"]')
  end

  it "links the contact icons, with text for screen readers and print" do
    get "/"

    expect(page).to have_css('a[data-controller="email"] svg.cv-icon-envelope[aria-hidden="true"]')
    expect(page).to have_css("a[title='Email'] .cv-contact-text")
    expect(page).to have_link("LinkedIn: linkedin.com/in/valeriy-shchetko", href: "https://www.linkedin.com/in/valeriy-shchetko/")
    expect(page).to have_css('a[href="https://www.linkedin.com/in/valeriy-shchetko/"] svg.cv-icon-linkedin')
    expect(page).to have_link("GitHub: github.com/vschetko", href: "https://github.com/vschetko")
    expect(page).to have_css('a[rel="me"][href="https://github.com/vschetko"] svg.cv-icon-github[aria-hidden="true"]')
  end

  it "offers the CV PDF in the page's language, on screen only" do
    get "/"
    expect(page).to have_css('.cv-contact li.screen-only a.cv-download[href="/cv.pdf"][download="Valerii-Shchetko-CV.pdf"]', text: "Download PDF")
    expect(page).to have_css('a.cv-download svg.cv-icon-pdf[aria-hidden="true"]')

    get "/pl"
    expect(page).to have_css('.cv-contact li.screen-only a.cv-download[href="/pl/cv.pdf"][download="Valerii-Shchetko-CV-PL.pdf"]', text: "Pobierz PDF")
  end

  it "links the current PDF by its digest, so no cache serves an older one" do
    renderer = instance_double(CvPdf::Renderer)
    allow(renderer).to receive(:render) { |directory| CvPdf::PAGES.each_key { File.write(File.join(directory, "#{_1}.pdf"), "%PDF-#{_1}") } }
    CvPdf.render(renderer:)

    get "/"
    expect(page).to have_css("a.cv-download[href='/cv.pdf?r=#{Digest::SHA256.hexdigest("%PDF-en").first(16)}']")

    get "/pl"
    expect(page).to have_css("a.cv-download[href='/pl/cv.pdf?r=#{Digest::SHA256.hexdigest("%PDF-pl").first(16)}']")
  end

  it "labels the email address for print, as the other contact links are" do
    get "/"

    expect(page).to have_css("a[data-controller='email'] .cv-contact-text .print-only", text: "Email:", visible: :all)
  end

  it "describes this site's project without AI tools" do
    get "/"

    project = page.find("section[aria-labelledby='projects'] article", text: "shchetkov.dev")
    expect(project.text).not_to match(/\bAI\b|Claude/)

    get "/pl"
    project = page.find("section[aria-labelledby='projects'] article", text: "shchetkov.dev")
    expect(project.text).not_to match(/\bAI\b|Claude/)
  end

  it "lists the projects, linking only the one with a public repository" do
    get "/"

    projects = page.find("section[aria-labelledby='projects']")
    expect(projects.all("h3").map { _1.text.strip }).to eq([
      "shchetkov.dev",
      "shipIT · In progress, coming soon",
      "Ticket preparation agent · Internal tool at AirHelp",
      "Multi-agent development setup · Internal tool at AirHelp"
    ])
    expect(projects).to have_css(
      'h3 a.cv-project-repo[href="https://github.com/vschetko/cv-app"][target="_blank"][rel="noopener"]' \
      '[aria-label="Source code of shchetkov.dev on GitHub"] svg.cv-icon-github[aria-hidden="true"]'
    )
    expect(projects).to have_css("a.cv-project-repo", count: 1)
    expect(projects.find("article", text: "Ticket preparation agent")).to have_css("li > span.cv-chip", text: "MCP")
    expect(page).to have_css('.cv-nav a[href="#projects"]', text: "Projects")

    get "/pl"
    expect(page).to have_css("h2", text: "Projekty")
    expect(page).to have_css("h3", text: "Agent do przygotowania ticketów · Narzędzie wewnętrzne w AirHelp")
  end

  it "lists each title held at a company with its own dates" do
    get "/"
    expect(page).to have_css(".cv-role", text: "Full-stack Developer Mar 2020 – Mar 2023")
    expect(page).to have_css(".cv-role", text: "Ruby on Rails Developer Jan 2018 – Feb 2020")
    expect(page).to have_css(".cv-role", text: "Junior Ruby on Rails Developer Apr 2017 – Dec 2017")

    get "/pl"
    expect(page).to have_css(".cv-role", text: "Junior Ruby on Rails Developer kwi 2017 – gru 2017")
  end

  it "shows AirHelp as one title held from June 2023 to December 2026" do
    get "/"

    card = page.find("#experience + .cv-section-body article.cv-card", text: "AirHelp")
    expect(card.all(".cv-role strong").map(&:text)).to eq([ "Product Engineer (Ruby on Rails)" ])
    expect(card).to have_css('.cv-role time[datetime="2026-12"]', text: "Dec 2026")
  end

  it "puts a job's bullets right after its latest title, so parsers credit them to it" do
    get "/"

    card = page.find("article.cv-card", text: "Flyforsinkelse.dk")
    after_bullets = card.all(".cv-bullets ~ .cv-role").map { _1.find("strong").text }
    expect(card.first(".cv-role").find("strong").text).to eq("Full-stack Developer")
    expect(after_bullets).to eq([ "Ruby on Rails Developer", "Junior Ruby on Rails Developer" ])
  end

  it "shows each job's company and location, the separator kept out of the location" do
    get "/"

    expect(page).to have_css("h3 .cv-muted", exact_text: "· Wrocław, Poland")
    expect(page).to have_css("h3 .cv-muted .cv-separator", text: "·")
  end

  it "repeats the switches in words in the footer, above the copyright line" do
    get "/"
    expect(page).to have_css("footer p.cv-footer-pickers + p", text: "© ")
    expect(page).to have_link("Wersja polska", href: "/pl")
    expect(page).to have_css('footer a[hreflang="pl"][lang="pl"]', text: "Wersja polska")
    expect(page).to have_css("footer button.cv-footer-theme[hidden]", text: "Light theme", visible: :all)

    get "/pl"
    expect(page).to have_link("English version", href: "/")
    expect(page).to have_css("footer button.cv-footer-theme", text: "Jasny motyw", visible: :all)
  end

  it "ends with a footer that says when the CV was last updated" do
    get "/"
    expect(page).to have_css("footer p", exact_text: "© #{Date.current.year} · Valerii Shchetko · Updated Dec 2026")
    expect(page).to have_css('footer time[datetime="2026-12-08"]', text: "Dec 2026")

    get "/pl"
    expect(page).to have_css("footer p", text: "Aktualizacja: gru 2026")
  end

  it "moves the Updated date when the Owner edits the Profile, in the footer, sitemap and structured data" do
    travel_to Time.zone.parse("2027-02-03 10:00") do
      Profile.instance.update!(headline_en: "Staff Engineer")
    end

    get "/"
    expect(page).to have_css('footer time[datetime="2027-02-03"]', text: "Feb 2027")
    data = JSON.parse(page.find('script[type="application/ld+json"]', visible: :all).text(:all))
    expect(data["dateModified"]).to eq("2027-02-03")

    get "/sitemap.xml"
    expect(response.body.scan(%r{<lastmod>(.*?)</lastmod>}).flatten.uniq).to eq([ "2027-02-03" ])
  end

  {
    "open_to_work" => [ "Open to work", "Szukam pracy", true ],
    "open_to_offers" => [ "Open to offers", "Rozważam nowe oferty", false ]
  }.each do |state, (english, polish, marked)|
    it "shows the Availability #{state} in both languages#{", marked green" if marked}" do
      Profile.instance.update!(availability: state)

      get "/"
      expect(page).to have_css(".cv-availability", exact_text: english)
      expect(page).to have_css(".cv-availability-open", count: marked ? 1 : 0)

      get "/pl"
      expect(page).to have_css(".cv-availability", exact_text: polish)
    end
  end

  it "says open to offers when the Owner is employed but no current Role exists" do
    Profile.instance.update_column(:availability, "employed")

    get "/"
    expect(page).to have_css(".cv-availability", exact_text: "Open to offers")
    get "/pl"
    expect(page).to have_css(".cv-availability", exact_text: "Rozważam nowe oferty")
  end

  it "shows a Link without an icon as text, and the others as icons" do
    create(:link, profile: Profile.instance, label: "Blog", url: "https://blog.example.com", display: "blog.example.com", icon: nil, position: 5)

    get "/"
    expect(page).to have_css("a.cv-contact-link.cv-contact-link-plain[href='https://blog.example.com']", text: "Blog: blog.example.com")
    expect(page).to have_no_css("a.cv-contact-link-plain[href='https://github.com/vschetko']")
    expect(page).to have_css("a[href='https://github.com/vschetko'] svg")
  end

  it "gives the site's address in the current language, for print only" do
    get "/"
    expect(page).to have_css('.cv-contact li.print-only a[href="http://www.example.com/"]', text: "Website: www.example.com", visible: :all)

    get "/pl"
    expect(page).to have_css('.cv-contact li.print-only a[href="http://www.example.com/pl"]', text: "Strona: www.example.com/pl", visible: :all)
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
        "sameAs" => [ "https://www.linkedin.com/in/valeriy-shchetko/", "https://github.com/vschetko" ]
      )
      expect(data["mainEntity"]["image"]).to match(%r{/assets/profile-\w+\.jpg\z})
    end

    it "dates the ProfilePage and describes the Person's home, school, skills and languages" do
      get "/"

      data = JSON.parse(page.find('script[type="application/ld+json"]', visible: :all).text(:all))
      person = data["mainEntity"]

      expect(data).to include("dateCreated" => "2026-12-05", "dateModified" => "2026-12-08")
      expect(person).to include(
        "homeLocation" => { "@type" => "Place", "name" => "Wrocław, Poland" },
        "alumniOf" => [ { "@type" => "CollegeOrUniversity", "name" => "Donetsk National University" } ],
        "knowsLanguage" => [ "English", "Polish", "Ukrainian", "Russian" ]
      )
      expect(person["knowsAbout"]).to eq(YAML.safe_load_file(BaseCv::CONTENT_PATH).fetch("skills").flat_map { |group|
        group["items_en"].split(/[,·](?![^()]*\))/).map(&:strip)
      })
      expect(person["knowsAbout"]).to include("Ruby on Rails", "Go (Gin, gRPC)", "AWS (EC2, ECS, EKS, Lambda, S3, RDS, SNS)")
      expect(person).not_to have_key("email")
      expect(person).not_to include("jobTitle", "worksFor") # no current job
    end

    it "names the current job and employer from the current Role" do
      experience = create(:experience, company: "Analytical Engines")
      create(:role, experience:, title: "Lead", start_on: Date.new(2026, 11), end_on: nil)

      get "/"

      person = JSON.parse(page.find('script[type="application/ld+json"]', visible: :all).text(:all))["mainEntity"]
      expect(person).to include("jobTitle" => "Lead", "worksFor" => { "@type" => "Organization", "name" => "Analytical Engines" })
    end
  end
end
