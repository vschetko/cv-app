require "rails_helper"

RSpec.describe BaseCv do
  subject(:cv) { described_class.new(content) }

  let(:content) do
    {
      "profile" => {
        "name" => "Ada Lovelace",
        "headline_en" => "Engineer",
        "headline_pl" => "Inżynierka",
        "location_en" => "London",
        "email" => "ada@example.com",
        "links" => [ { "label" => "GitHub", "url" => "https://github.com/ada", "display" => "github.com/ada" } ]
      },
      "summary_en" => "English summary",
      "summary_pl" => "",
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
      "recruitment_consent_pl" => "Zgoda."
    }
  end

  it "reads translated fields in the current locale" do
    I18n.with_locale(:pl) { expect(cv.profile.headline).to eq("Inżynierka") }
    expect(cv.profile.headline).to eq("Engineer")
  end

  it "falls back to English when the Polish value is missing or empty" do
    I18n.with_locale(:pl) do
      expect(cv.profile.location).to eq("London")
      expect(cv.summary).to eq("English summary")
      expect(cv.experiences.first.bullets).to eq([ "Built the engine." ])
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

  it "returns empty lists for sections the content leaves out" do
    expect(cv.skill_groups).to eq([])
    expect(cv.education).to eq([])
    expect(cv.languages).to eq([])
  end

  describe "the real content in config/cv.yml" do
    subject(:cv) { described_class.load }

    it "loads in both languages with every section filled" do
      %i[en pl].each do |locale|
        I18n.with_locale(locale) do
          expect(cv.profile.name).to eq("Valerii Shchetko")
          expect([ cv.profile.headline, cv.summary, cv.meta_description ]).to all(be_present)
          expect(cv.skill_groups).to all(have_attributes(name: be_present, items: be_present))
          expect(cv.experiences).to all(have_attributes(company: be_present, roles: be_present))
          expect(cv.education).to be_present
          expect(cv.languages).to all(have_attributes(name: be_present, level: be_present))
        end
      end
    end
  end
end
