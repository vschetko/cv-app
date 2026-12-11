require "rails_helper"

RSpec.describe CvHelper, type: :helper do
  describe "the CV's address per language" do
    it "puts English at the root and the other languages under their code" do
      expect(helper.cv_url(:en)).to eq("http://test.host/")
      expect(helper.cv_url("pl")).to eq("http://test.host/pl")
      expect(helper.cv_link_path("en")).to eq("/")
      expect(helper.cv_link_path(:pl)).to eq("/pl")
      expect(helper.cv_urls).to eq("en" => "http://test.host/", "pl" => "http://test.host/pl")
    end

    it "keeps a Variant's link in the path" do
      variant = create(:variant, company: "Acme Corp")

      expect(helper.cv_link_path(:en, variant)).to eq("/?for=acme-corp-#{variant.token}")
      expect(helper.cv_link_path(:pl, variant)).to eq("/pl?for=acme-corp-#{variant.token}")
    end

    it "names each language the Open Graph way" do
      expect([ helper.cv_og_locale(:en), helper.cv_og_locale("pl") ]).to eq(%w[en_US pl_PL])
    end
  end

  describe "#cv_section_heading" do
    it "renders the section title with the path ../ before it, kept out of its text" do
      html = Capybara.string(helper.cv_section_heading("skills"))

      expect(html).to have_css("h2#skills", exact_text: "Skills")
      expect(html.all('h2 > span.cv-path[aria-hidden="true"] > span.cv-char').map { _1["data-char"] }.join).to eq("../")
    end
  end

  describe "#cv_section_title" do
    it "names a section, and the Why section with the Variant's company" do
      cv = VariantCv.new(BaseCv.new(profile: build(:profile)), build(:variant, company: "Acme Corp"))

      expect(helper.cv_section_title("skills", cv)).to eq("Skills")
      expect(helper.cv_section_title("why", cv)).to eq("Why Acme Corp")
      I18n.with_locale(:pl) { expect(helper.cv_section_title("why", cv)).to eq("Dlaczego Acme Corp") }
    end
  end

  describe "#cv_section" do
    it "renders a section labelled by its heading, around the given content" do
      html = Capybara.string(helper.cv_section("projects", class: "screen-only") { tag.p("Body") })

      expect(html).to have_css('section.screen-only[aria-labelledby="projects"] > h2#projects + p', text: "Body")
    end

    it "takes another title" do
      html = Capybara.string(helper.cv_section("why", title: "Why Acme") { tag.p("Body") })

      expect(html).to have_css("section[aria-labelledby=why] > h2#why", exact_text: "Why Acme")
    end
  end

  describe "#cv_recruitment_consent" do
    it "gives the consent line in Polish only" do
      expect(helper.cv_recruitment_consent).to be_nil
      I18n.with_locale(:pl) { expect(helper.cv_recruitment_consent).to start_with("Wyrażam zgodę").and end_with("RODO.") }
    end
  end
end
