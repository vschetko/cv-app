require "rails_helper"

RSpec.describe BaseCv do
  include ActiveSupport::Testing::TimeHelpers

  subject(:cv) { described_class.new(content, profile:) }

  let(:profile) do
    create(:profile, headline_pl: "Inżynierka", summary_pl: "", updated_at: Time.zone.parse("2026-01-10")).tap do |profile|
      create(:link, profile:, label: "LinkedIn", url: "https://linkedin.com/in/ada", display: "linkedin.com/in/ada", icon: "linkedin", position: 2)
      create(:link, profile:, label: "Blog", url: "https://ada.example.com", display: "ada.example.com", icon: nil, position: 1)
      profile.update_column(:updated_at, Time.zone.parse("2026-01-10"))
    end
  end

  let(:content) do
    {
      "created" => "2025-06-01",
      "updated" => "2025-12-01",
      "experiences" => [
        {
          "company" => "Analytical Engines",
          "location_en" => "Remote",
          "roles" => [
            { "title" => "Lead", "start" => "2020-03" },
            { "title" => "Engineer", "start" => "2018-01", "end" => "2020-03" }
          ],
          "bullets_en" => [ "Built the engine." ]
        }
      ],
      "projects" => [
        { "name_en" => "Engine", "name_pl" => "Silnik", "description_en" => "Computes.", "stack" => "Ruby, Go",
          "url" => "https://example.com/engine" },
        { "name_en" => "Notes", "context_en" => "Internal", "description_en" => "Annotates.", "stack" => "SQL" }
      ],
      "recruitment_consent_pl" => "Zgoda."
    }
  end

  it "reads the Profile from its record, in the current locale" do
    expect(cv.profile).to have_attributes(first_name: "Ada", last_name: "Lovelace", name: "Ada Lovelace", headline: "Engineer")
    I18n.with_locale(:pl) { expect(cv.profile.headline).to eq("Inżynierka") }
  end

  it "falls back to English when the Polish value is missing or empty" do
    I18n.with_locale(:pl) do
      expect(cv.profile.location).to eq("London")
      expect(cv.summary).to eq("English summary")
      expect(cv.meta_description).to eq("Ada, an engineer in London.")
      expect(cv.experiences.first.bullets).to eq([ "Built the engine." ])
    end
  end

  it "splits the email address into its user and domain" do
    expect(cv.profile).to have_attributes(email_user: "ada", email_domain: "example.com")
  end

  it "lists the Links in the Owner's order" do
    expect(cv.profile.links.map(&:label)).to eq(%w[Blog LinkedIn])
    expect(cv.profile.links.last).to have_attributes(url: "https://linkedin.com/in/ada", display: "linkedin.com/in/ada", icon: "linkedin")
  end

  describe "Availability" do
    def availability(locale) = I18n.with_locale(locale) { described_class.new(content, profile:).profile.availability }

    it "says the Owner is open to work, in each language" do
      expect(availability(:en)).to have_attributes(state: "open_to_work", text: "Open to work", open_to_work?: true)
      expect(availability(:pl)).to have_attributes(state: "open_to_work", text: "Szukam pracy")
    end

    it "says the Owner is open to offers, in each language" do
      profile.update!(availability: "open_to_offers")

      expect(availability(:en)).to have_attributes(state: "open_to_offers", text: "Open to offers", open_to_work?: false)
      expect(availability(:pl)).to have_attributes(state: "open_to_offers", text: "Rozważam nowe oferty")
    end

    it "shows the current Role and its company when the Owner is employed" do
      profile.update_column(:availability, "employed")

      expect(availability(:en)).to have_attributes(state: "employed", text: "Lead @ Analytical Engines")
      expect(availability(:pl)).to have_attributes(state: "employed", text: "Lead @ Analytical Engines")
    end

    it "says open to offers when the Owner is employed but the current Role has ended" do
      profile.update_column(:availability, "employed")
      content["experiences"].first["roles"].first["end"] = "2026-11"

      expect(availability(:en)).to have_attributes(state: "open_to_offers", text: "Open to offers")
      expect(availability(:pl)).to have_attributes(state: "open_to_offers", text: "Rozważam nowe oferty")
    end
  end

  describe "the Updated date" do
    it "is the Profile's last change when that is later than the file's" do
      expect(cv.updated_on).to eq(Date.new(2026, 1, 10))
    end

    it "is the file's date when that is later than the Profile's last change" do
      content["updated"] = "2026-02-01"

      expect(cv.updated_on).to eq(Date.new(2026, 2, 1))
    end

    it "moves when a Link changes" do
      travel_to Time.zone.parse("2026-03-05 12:00") do
        profile.links.first.update!(display: "blog")
      end

      expect(described_class.new(content, profile: profile.reload).updated_on).to eq(Date.new(2026, 3, 5))
    end
  end

  it "keeps the recruitment consent Polish-only, without a fallback" do
    expect(cv.recruitment_consent).to be_nil
    I18n.with_locale(:pl) { expect(cv.recruitment_consent).to eq("Zgoda.") }
  end

  it "turns role dates into months, with no end date for the current role" do
    current, earlier = cv.experiences.first.roles

    expect(current.start_on).to eq(Date.new(2020, 3, 1))
    expect(current).to be_current
    expect(earlier.end_on).to eq(Date.new(2020, 3, 1))
    expect(earlier).not_to be_current
  end

  it "knows the current role and where it is held, and none once it has ended" do
    expect(cv.current_role.title).to eq("Lead")
    expect(cv.current_experience.company).to eq("Analytical Engines")

    content["experiences"].first["roles"].first["end"] = "2024-01"
    ended = described_class.new(content, profile:)
    expect(ended.current_role).to be_nil
    expect(ended.current_experience).to be_nil
  end

  it "reads projects in the current locale, with an optional link and context" do
    engine, notes = cv.projects

    expect(engine).to have_attributes(name: "Engine", stack: "Ruby, Go", url: "https://example.com/engine", context: nil)
    expect(notes).to have_attributes(name: "Notes", context: "Internal", url: nil)
    I18n.with_locale(:pl) do
      expect(cv.projects.map(&:name)).to eq(%w[Silnik Notes])
      expect(cv.projects.last.description).to eq("Annotates.")
    end
  end

  it "returns empty lists for sections the content leaves out" do
    expect(cv.skill_groups).to eq([])
    expect(cv.education).to eq([])
    expect(cv.languages).to eq([])
  end

  it "finds the current Role from the file alone" do
    Tempfile.create([ "cv", ".yml" ]) do |file|
      file.write(content.to_yaml)
      file.flush

      expect(described_class.current_role(file.path).title).to eq("Lead")
    end
  end

  describe "the real content in config/cv.yml" do
    subject(:cv) { described_class.load }

    before { BaseCv::Import.call }

    it "loads in both languages with every section filled" do
      %i[en pl].each do |locale|
        I18n.with_locale(locale) do
          expect(cv.profile.name).to eq("Valerii Shchetko")
          expect([ cv.profile.headline, cv.summary, cv.meta_description ]).to all(be_present)
          expect(cv.meta_description.length).to be <= 160 # longer gets cut off in search results
          expect(cv.skill_groups).to all(have_attributes(name: be_present, items: be_present))
          expect(cv.experiences).to all(have_attributes(company: be_present, roles: be_present))
          expect(cv.projects).to all(have_attributes(name: be_present, description: be_present, stack: be_present))
          expect(cv.education).to be_present
          expect(cv.languages).to all(have_attributes(name: be_present, level: be_present))
        end
      end
    end
  end
end
