require "rails_helper"

RSpec.describe "Variant page", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let!(:variant) do
    create(:variant, company: "Acme Corp", summary_en: "Tailored for Acme.", summary_pl: "Dla Acme.",
      why_en: "Acme builds trains.", why_pl: "Acme buduje pociągi.", email: "acme@shchetkov.dev", phone: "+48 (71) 600-100")
  end

  def page = Capybara.string(response.body)
  def visit_variant(path = "/", **params) = get(path, params: { for: variant.link_param, **params })

  it "shows the Variant's summary, its Why section and its contact details in English" do
    visit_variant

    expect(response).to have_http_status(:ok)
    expect(page).to have_css(".cv-summary", exact_text: "Tailored for Acme.")
    expect(page.all("h2").map(&:text)).to eq([ "Summary", "Why Acme Corp", "Skills", "Experience", "Education", "Languages", "Projects" ])
    expect(page).to have_css("section[aria-labelledby=why] > h2#why + .cv-section-body > p.cv-summary", text: "Acme builds trains.")
    expect(page).to have_css('.cv-nav li:nth-child(2) a[href="#why"]', text: "Why Acme Corp")
    expect(page).to have_css('a[data-controller="email"][data-email-user-value="acme"][data-email-domain-value="shchetkov.dev"]')
    expect(page).to have_css("noscript", text: "Email: acme (at) shchetkov.dev", visible: :all)
    expect(response.body).not_to include("val@shchetkov.dev", "acme@shchetkov.dev")
    phone = page.find('.cv-contact a.cv-contact-link[href="tel:+4871600100"][title="Phone"]')
    expect(phone).to have_css('svg.cv-icon-telephone[aria-hidden="true"]')
    expect(phone).to have_css(".cv-contact-text", exact_text: "Phone: +48 (71) 600-100")
  end

  it "shows them in Polish" do
    visit_variant("/pl")

    expect(page).to have_css(".cv-summary", exact_text: "Dla Acme.")
    expect(page).to have_css("h2#why", text: "Dlaczego Acme Corp")
    expect(page).to have_css('.cv-nav a[href="#why"]', text: "Dlaczego Acme Corp")
    expect(page).to have_css("#why + .cv-section-body p", text: "Acme buduje pociągi.")
    expect(page).to have_css(".cv-contact-text", exact_text: "Telefon: +48 (71) 600-100")
  end

  it "names the company and the job title in the Polish consent line, for print" do
    variant.update!(job_title: "Senior Ruby on Rails Engineer")

    visit_variant("/pl")
    expect(page).to have_css(".cv-consent.print-only", visible: :all,
      text: "przez Acme Corp w celu przeprowadzenia procesu rekrutacji na stanowisko Senior Ruby on Rails Engineer, zgodnie z RODO.")

    visit_variant
    expect(page).to have_no_css(".cv-consent", visible: :all)

    get "/pl"
    expect(page).to have_css(".cv-consent", visible: :all, text: "dla potrzeb procesu rekrutacji zgodnie z RODO.")
    expect(page).to have_no_css(".cv-consent", visible: :all, text: "Acme Corp")
  end

  it "shows the Base CV's summary, no Why section and the Profile's email where the Variant has none" do
    variant.update!(summary_en: "", summary_pl: "", why_en: "", why_pl: "", email: "", phone: "")

    visit_variant
    expect(page).to have_css(".cv-summary", text: Profile.instance.summary_en.squish)
    expect(page).to have_no_css("#why")
    expect(page).to have_no_css('.cv-nav a[href="#why"]')
    expect(page).to have_css('a[data-controller="email"][data-email-user-value="val"]')
    expect(page).to have_no_css('a[href^="tel:"]')
  end

  it "keeps the Availability and the current job from the Base CV" do
    experience = create(:experience, company: "Analytical Engines")
    create(:role, experience:, title: "Lead", start_on: Date.new(2026, 11), end_on: nil)
    Profile.instance.update!(availability: "employed")

    visit_variant

    expect(page).to have_css(".cv-availability", exact_text: "Lead @ Analytical Engines")
    person = JSON.parse(page.find('script[type="application/ld+json"]', visible: :all).text(:all))["mainEntity"]
    expect(person).to include("jobTitle" => "Lead", "worksFor" => { "@type" => "Organization", "name" => "Analytical Engines" })
  end

  describe "Highlight and Hide" do
    def choose(item, choice) = variant.choices.create!(item_type: item.class.name, item_id: item.id, choice:)
    def skill(name) = Skill.find_by!(name_en: name)
    def chips(group) = page.find(".cv-skills dt", exact_text: group).find(:xpath, "..").all(".cv-chip").map(&:text)
    def knows_about = JSON.parse(page.find('script[type="application/ld+json"]', visible: :all).text(:all)).dig("mainEntity", "knowsAbout")

    it "moves highlighted Skills and Projects to the top and marks them, keeps Experiences in date order, and leaves hidden items out" do
      choose(skill("Redis"), "highlight")
      choose(skill("dbt"), "highlight")
      choose(skill("MySQL"), "hide")
      choose(Experience.find_by!(company: "Codica"), "highlight")
      choose(Experience.find_by!(company: "Flyforsinkelse.dk"), "hide")
      choose(Project.find_by!(name_en: "Ticket preparation agent"), "highlight")
      choose(Project.find_by!(name_en: "shipIT"), "hide")

      visit_variant

      expect(chips("Data").first(4)).to eq(%w[Redis dbt PostgreSQL DynamoDB])
      expect(chips("Data")).not_to include("MySQL")
      expect(page.all(".cv-chip.cv-highlight").map(&:text)).to eq(%w[Redis dbt])
      expect(page.all(".cv-card h3").map { it.text.split(" ·").first.strip }.first(2)).to eq(%w[AirHelp Codica])
      expect(page.all(".cv-card.cv-highlight h3").map { it.text.split(" ·").first.strip }).to eq([ "Codica", "Ticket preparation agent" ])
      expect(page.all(".cv-project h3").map { it.text.split(" ·").first.strip }).to eq([ "Ticket preparation agent", "shchetkov.dev", "Multi-agent development setup" ])
      expect(response.body).not_to include("Flyforsinkelse.dk", "shipIT")
      expect(knows_about).to include("Redis", "dbt")
      expect(knows_about).not_to include("MySQL")
    end

    it "drops a skill group, and a section, with nothing shown, with their navigation links" do
      SkillGroup.find_by!(name_en: "Data").skills.each { choose(it, "hide") }
      Project.find_each { choose(it, "hide") }

      visit_variant

      expect(page).to have_no_css(".cv-skills dt", text: "Data")
      expect(page).to have_no_css("#projects")
      expect(page).to have_no_css('.cv-nav a[href="#projects"]')
      expect(knows_about).not_to include("PostgreSQL")
    end

    it "marks nothing on the Base CV" do
      choose(skill("Redis"), "highlight")
      choose(skill("MySQL"), "hide")

      get "/"

      expect(page).to have_no_css(".cv-highlight")
      expect(chips("Data").first(2)).to eq(%w[PostgreSQL MySQL])
    end
  end

  it "dates the page by the Variant's last change when it is later than the Base CV's" do
    travel_to(Time.zone.parse("2027-03-04 10:00")) { variant.touch }

    visit_variant
    expect(page).to have_css('footer time[datetime="2027-03-04"]', text: "Mar 2027")

    get "/"
    expect(page).to have_css('footer time[datetime="2026-12-08"]')
  end

  it "keeps the link in both language switches, and the site's own address without it" do
    visit_variant

    expect(page).to have_css(".cv-language a[href='/pl?for=#{variant.link_param}']")
    expect(page).to have_css(".cv-footer-pickers a[href='/pl?for=#{variant.link_param}']", text: "Wersja polska")
    expect(page).to have_css('.cv-contact li.print-only a[href="http://www.example.com/"]', visible: :all)
    expect(page).to have_css('meta[property="og:url"][content="http://www.example.com/"]', visible: :all)
    data = JSON.parse(page.find('script[type="application/ld+json"]', visible: :all).text(:all))
    expect(data["url"]).to eq("http://www.example.com/")

    visit_variant("/pl")
    expect(page).to have_css(".cv-language a[href='/?for=#{variant.link_param}']")
  end

  it "links the Variant's own CV PDF, with its link, once it is rendered" do
    render_cv_pdfs(base_only: true)
    visit_variant
    expect(page).to have_no_css("a.cv-download")

    render_cv_pdfs
    visit_variant
    expect(CvPdf.digest(:en, variant)).not_to eq(CvPdf.digest(:en))
    expect(page).to have_css("a.cv-download[href='/cv.pdf?for=#{variant.link_param}&r=#{CvPdf.digest(:en, variant)}']")
  end

  it "finds the Variant through a link with an old company name" do
    get "/", params: { for: "old-name-#{variant.token}" }

    expect(page).to have_css("h2#why", text: "Why Acme Corp")
    expect(page).to have_css(".cv-language a[href='/pl?for=#{variant.link_param}']")
  end

  it "keeps itself out of search engines, caches and prefetches, and sets no cookie" do
    ActionController::Base.allow_forgery_protection = true
    visit_variant

    expect(response.headers["X-Robots-Tag"]).to eq("noindex")
    expect(response.headers["Cache-Control"]).to eq("private, no-store")
    expect(response.headers["Set-Cookie"]).to be_blank
    expect(response.headers["Referrer-Policy"]).to eq("strict-origin-when-cross-origin")
    expect(page).to have_css('meta[name="robots"][content="noindex"]', visible: :all)
    expect(page).to have_css('meta[name="turbo-prefetch"][content="false"]', visible: :all)
    expect(page).to have_no_css('link[rel="canonical"]', visible: :all)
    expect(page).to have_no_css("link[hreflang]", visible: :all)
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  [ "unknown-#{"x" * 24}", "", "acme", "-" ].each do |value|
    it "shows the Base CV for the link #{value.inspect}" do
      get "/", params: { for: value }

      expect(response).to have_http_status(:ok)
      expect(page).to have_no_css("#why")
      expect(page).to have_css(".cv-language a[href='/pl']")
      expect(page).to have_css('link[rel="canonical"]', visible: :all)
      expect(response.headers["X-Robots-Tag"]).to be_nil
    end
  end

  it "shows the Base CV for a link given as a list" do
    get "/?for[]=#{variant.link_param}"

    expect(response).to have_http_status(:ok)
    expect(page).to have_no_css("#why")
  end

  it "leaves the Base CV page as it was" do
    get "/"

    expect(page).to have_no_css("#why")
    expect(page).to have_no_css('a[href^="tel:"]')
    expect(page).to have_css(".cv-language a[href='/pl']")
    expect(page).to have_no_css('meta[name="robots"]', visible: :all)
    expect(page).to have_no_css('meta[name="turbo-prefetch"]', visible: :all)
    expect(page).to have_css('link[rel="canonical"][href="http://www.example.com/"]', visible: :all)
    expect(page).to have_css('link[rel="alternate"][hreflang="x-default"]', visible: :all)
    expect(response.headers["Cache-Control"]).to eq("max-age=0, private, must-revalidate")
    expect(response.headers["X-Robots-Tag"]).to be_nil
  end

  it "keeps the link out of the log" do
    log = StringIO.new
    logger = ActiveSupport::Logger.new(log)
    allow(Rails).to receive(:logger).and_return(logger)
    allow(ActionController::Base).to receive(:logger).and_return(logger)

    visit_variant

    expect(log.string).to include('Started GET "/?for=[FILTERED]"', 'Parameters: {"for" => "[FILTERED]"}')
    expect(log.string).not_to include(variant.token)
  end

  it "filters only the for parameter" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    expect(filter.filter("for" => "acme-x", "format" => "pdf", "r" => "abc")).to eq("for" => "[FILTERED]", "format" => "pdf", "r" => "abc")
  end
end
