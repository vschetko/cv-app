require "rails_helper"
require "pdf-reader"

RSpec.describe "CV PDF" do
  WHY = {
    "en" => "Acme Corp builds the booking platform I would most like to work on: a Rails monolith with a large Postgres " \
            "database, background jobs at scale and a team that ships every day. I have spent three years making a " \
            "similar system faster and safer at AirHelp, from slow queries to flaky jobs, and I would bring that " \
            "experience here. I also like that Acme Corp works in small product teams that own their features from " \
            "the first sketch to the metrics after release, which is how I work best and like working.",
    "pl" => "Acme Corp buduje platformę rezerwacyjną, przy której najbardziej chciałbym pracować: monolit w Rails z " \
            "dużą bazą Postgres, zadania w tle na dużą skalę i zespół, który wdraża codziennie. Przez trzy lata " \
            "przyspieszałem i zabezpieczałem podobny system w AirHelp, od wolnych zapytań po niestabilne zadania, " \
            "i chcę wnieść to doświadczenie. Podoba mi się też, że w Acme Corp małe zespoły produktowe prowadzą " \
            "swoje funkcje od pierwszego szkicu do metryk po wdrożeniu, a właśnie w taki sposób lubię pracować."
  }.freeze

  before(:context) do
    BaseCv::Import.call
    @directory = Pathname(Dir.mktmpdir)
    @printed_text = {}
    RSpec::Mocks.with_temporary_scope do
      stub_const("CvPdf::DIRECTORY", @directory)
      @variant = Variant.create!(company: "Acme Corp", summary_en: "A summary written for Acme Corp.",
        summary_pl: "Podsumowanie napisane dla Acme Corp.", why_en: WHY["en"], why_pl: WHY["pl"],
        email: "acme@example.com", phone: "+48 600 100 200", job_title: "Senior Ruby on Rails Engineer")
      allow_any_instance_of(CvPdf::Renderer).to receive(:render).and_wrap_original do |original, directory, pages|
        original.call(directory, pages) do |key, page|
          page.command("Emulation.setEmulatedMedia", media: "print")
          @printed_text[key] = page.evaluate(<<~JS)
            (() => {
              const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT)
              const visible = []
              while (walker.nextNode()) {
                let box = walker.currentNode.parentElement
                while (getComputedStyle(box).display === "contents") box = box.parentElement
                const rect = box.getBoundingClientRect()
                const shown = box.checkVisibility({ opacityProperty: true, visibilityProperty: true }) &&
                  rect.width > 1 && rect.height > 1 && getComputedStyle(box).color !== "rgb(255, 255, 255)"
                if (shown) visible.push(walker.currentNode.textContent)
              }
              return visible.join(" ")
            })()
          JS
        end
      end
      allow(Ferrum::Browser).to receive(:new).and_wrap_original do |original, **options|
        @browser_options = options[:browser_options]
        original.call(**options)
      end
      CvPdfJob.perform_now
    end
  end

  after(:context) do
    FileUtils.remove_entry(@directory)
    Variant.destroy_all
    Revision.delete_all
    Profile.destroy_all
    Experience.destroy_all
    BaseCv::ImportedSection.delete_all
    Education.delete_all
    SkillGroup.destroy_all
    Language.delete_all
    Project.destroy_all
  end

  def file(key) = @directory.join("#{key}.pdf")
  def reader(key) = PDF::Reader.new(file(key))
  def text(key) = reader(key).pages.map(&:text).join("\n")
  def words(text) = text.downcase.scan(/[\p{L}\p{N}]+/).to_set

  %w[en pl].each do |locale|
    context "in #{locale.upcase}" do
      around { |example| I18n.with_locale(locale) { example.run } }

      let(:cv) { BaseCv.load }
      let(:pdf_text) { text(locale) }

      it "fits on at most 2 pages and stays well under the 2.5 MB parser limit" do
        expect(reader(locale).page_count).to be <= 2
        expect(File.size(file(locale))).to be < 2.5.megabytes
      end

      it "starts with the owner's name" do
        expect(pdf_text.lstrip.lines.first.strip).to eq(cv.profile.name)
      end

      it "has the section headings in source order" do
        headings = %w[summary skills experience education languages].map { I18n.t("cv.sections.#{_1}").upcase }
        lines = pdf_text.lines.map(&:strip)

        expect(headings.map { lines.index(_1) }).to all(be_an(Integer))
        expect(headings.map { lines.index(_1) }).to eq(headings.map { lines.index(_1) }.sort)
      end

      it "names each contact detail in text, with the site's real address" do
        expect(pdf_text).to include("#{I18n.t("cv.email_title")}: #{cv.profile.email}")
        expect(pdf_text).to include("#{I18n.t("cv.website")}: shchetkov.dev")
        expect(pdf_text).not_to include("127.0.0.1")
        expect(pdf_text).not_to include(I18n.t("cv.download_pdf"))
      end

      it "prints each skill group on one line with its name" do
        cv.skill_groups.each do |group|
          expect(pdf_text).to match(/^#{Regexp.escape(group.name)}: \S/)
        end
      end

      it "lists each Experience with its company and Role titles, newest first" do
        companies = cv.experiences.map(&:company)

        expect(companies).to eq(%w[AirHelp Flyforsinkelse.dk Codica])
        expect(companies.map { pdf_text.index(_1) }).to eq(companies.map { pdf_text.index(_1) }.sort)
        cv.experiences.flat_map(&:roles).each { |role| expect(pdf_text).to include(role.title) }
      end

      it "lists Education as db/seeds/cv.yml has it" do
        YAML.safe_load_file(BaseCv::Import::SEED_PATH).fetch("education").each do |entry|
          expect(pdf_text.squish).to include("#{entry["degree_#{locale}"]}, #{entry["school_#{locale}"]} #{entry["start"]} – #{entry["end"]}")
        end
      end

      it "lists the Languages as before they moved into the database" do
        expected = {
          "en" => [ "English: C1", "Polish: B2", "Ukrainian: native", "Russian: native" ],
          "pl" => [ "angielski: C1", "polski: B2", "ukraiński: ojczysty", "rosyjski: ojczysty" ]
        }.fetch(locale)

        expect(expected.map { pdf_text.squish.index(_1) }).to all(be_an(Integer))
        expect(expected.map { pdf_text.squish.index(_1) }).to eq(expected.map { pdf_text.squish.index(_1) }.sort)
      end

      it "marks job bullets with a bullet character" do
        first_words = cv.experiences.first.bullets.first.split.first(3).join(" ")

        expect(pdf_text).to match(/•[[:space:]]+#{Regexp.escape(first_words)}/)
      end

      it "contains no text that isn't visible on the printed page" do
        expect(words(pdf_text) - words(@printed_text.fetch(locale))).to be_empty
      end

      it "embeds Inter as real fonts, not Type 3 drawings, which viewers blur and parsers misread" do
        pdf = reader(locale)
        fonts = pdf.pages.flat_map { |page| page.fonts.values.map { pdf.objects.deref(it) } }

        expect(fonts.map { it[:Subtype] }.uniq).to eq([ :Type0 ])
        expect(fonts.map { it[:BaseFont].to_s.sub(/\A[A-Z]{6}\+/, "") }.uniq).to all(start_with("Inter"))
      end

      it "is a tagged PDF with its language and an outline" do
        objects = reader(locale).objects
        catalog = objects.deref(objects.trailer[:Root])

        expect(objects.deref(catalog[:MarkInfo])).to include(Marked: true)
        expect(catalog[:Lang]).to eq(locale)
        expect(catalog[:Outlines]).to be_present
      end
    end
  end

  it "renders through the job, with Chromium's sandbox off, and records each file's digest" do
    expect(@browser_options).to eq("no-sandbox" => nil)
    keys = %W[en pl variants/#{@variant.id}/en variants/#{@variant.id}/pl]
    expect(JSON.parse(@directory.join("render.json").read)["digests"])
      .to eq(keys.index_with { Digest::SHA256.file(file(it)).hexdigest.first(16) })
  end

  %w[en pl].each do |locale|
    context "for a Variant in #{locale.upcase}" do
      around { |example| I18n.with_locale(locale) { example.run } }

      let(:key) { "variants/#{@variant.id}/#{locale}" }
      let(:pdf_text) { text(key) }

      it "fits a 500-character Why note, a phone and an email on at most 2 pages" do
        expect(WHY.fetch(locale).length).to eq(500)
        expect(reader(key).page_count).to be <= 2
      end

      it "has the Why section right after the summary, which replaces the Base CV's" do
        headings = [ I18n.t("cv.sections.summary"), I18n.t("cv.sections.why", company: "Acme Corp"), I18n.t("cv.sections.skills") ]
        lines = pdf_text.lines.map(&:strip)

        expect(headings.map { lines.index(it.upcase) }).to all(be_an(Integer))
        expect(headings.map { lines.index(it.upcase) }).to eq(headings.map { lines.index(it.upcase) }.sort)
        expect(pdf_text.squish).to include(@variant.summary, WHY.fetch(locale).squish)
        expect(pdf_text.squish).not_to include(BaseCv.load.summary.squish.first(40))
      end

      it "ends with the Variant's own consent line in Polish only" do
        consent = VariantCv.new(BaseCv.load, @variant).recruitment_consent

        if locale == "pl"
          expect(consent).to include("przez Acme Corp", "na stanowisko Senior Ruby on Rails Engineer")
          expect(pdf_text.squish).to end_with(consent.squish)
        else
          expect(consent).to be_nil
          expect(pdf_text).not_to include("RODO")
        end
      end

      it "names the Variant's email and phone in text" do
        expect(pdf_text).to include("#{I18n.t("cv.email_title")}: acme@example.com")
        expect(pdf_text).to include("#{I18n.t("cv.phone")}: +48 600 100 200")
      end

      it "contains no text that isn't visible on the printed page" do
        expect(words(pdf_text) - words(@printed_text.fetch(key))).to be_empty
      end
    end
  end

  it "leaves the Projects out of both PDFs" do
    expect(text("en")).not_to include("shipIT")
    expect(text("pl")).not_to include("shipIT")
  end

  it "ends the Polish PDF with the recruitment consent line, which the English one doesn't have" do
    consent = I18n.t("cv.recruitment_consent", locale: :pl)

    expect(text("pl").squish).to end_with(consent.squish)
    expect(text("en")).not_to include(consent.first(30))
  end
end
