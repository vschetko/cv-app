require "rails_helper"

RSpec.describe BaseCv::Import do
  let(:yaml) { YAML.safe_load_file(BaseCv::CONTENT_PATH) }

  it "copies the Profile and its Links from config/cv.yml when there is none" do
    expect(described_class.call).to include("Profile")

    profile = Profile.instance
    data = yaml.fetch("profile")
    expect(profile).to have_attributes(
      first_name: data["first_name"], last_name: data["last_name"], email: data["email"],
      availability: data["availability"], headline_en: data["headline_en"], summary_pl: data["summary_pl"],
      meta_description_en: data["meta_description_en"]
    )
    expect(profile.links.map { |link| link.slice(:label, :url, :display, :icon) })
      .to eq(data["links"].map { |link| link.slice("label", "url", "display", "icon") })
    expect(profile.links.map(&:position)).to eq((0...data["links"].size).to_a)
  end

  it "copies the Experiences with their Roles and bullets, pairing English and Polish bullets by position" do
    expect(described_class.call).to include("Experience")

    data = yaml.fetch("experiences")
    experiences = Experience.newest_first.includes(:roles, :bullets)
    expect(experiences.map(&:company)).to eq(data.map { _1["company"] })
    experiences.zip(data).each do |experience, source|
      expect(experience).to have_attributes(location_en: source["location_en"], location_pl: source["location_pl"])
      expect(experience.roles.map { [ _1.title, _1.start_on.strftime("%Y-%m"), _1.end_on&.strftime("%Y-%m") ] })
        .to eq(source["roles"].map { [ _1["title"], _1["start"].to_s, _1["end"]&.to_s ] })
      expect(experience.bullets.map { [ _1.text_en, _1.text_pl ] }).to eq(source["bullets_en"].zip(source["bullets_pl"]))
      expect(experience.bullets.map(&:position)).to eq((0...source["bullets_en"].size).to_a)
    end
  end

  it "copies Education from config/cv.yml when there is none" do
    expect(described_class.call).to include("Education")

    expect(Education.order(:id).map { |entry| entry.slice(:degree_en, :degree_pl, :school_en, :school_pl, :start_year, :end_year) })
      .to eq(yaml.fetch("education").map { |entry|
        { **entry.slice("degree_en", "degree_pl", "school_en", "school_pl"), "start_year" => entry["start"], "end_year" => entry["end"] }
      })
  end

  it "keeps the file's date as the imported rows' change time" do
    described_class.call

    changed_at = Time.zone.parse(yaml.fetch("updated"))
    expect(Profile.instance).to have_attributes(created_at: changed_at, updated_at: changed_at)
    [ Link, Experience, Role, Bullet, Education ].each do |model|
      expect(model.pluck(:created_at, :updated_at).flatten.uniq).to eq([ changed_at ])
    end
  end

  it "changes nothing when run again" do
    described_class.call

    expect { expect(described_class.call).to eq([]) }
      .not_to(change { [ Profile, Link, Experience, Role, Bullet, Education ].map { _1.pluck(:id, :updated_at) } })
  end

  it "doesn't bring back Experiences the Owner deleted" do
    described_class.call
    Experience.destroy_all

    expect(described_class.call).to eq([])
    expect(Experience.count).to eq(0)
  end

  it "doesn't bring back Education the Owner deleted" do
    described_class.call
    Education.destroy_all

    expect(described_class.call).to eq([])
    expect(Education.count).to eq(0)
  end

  context "when the Profile in the file is Employed" do
    before do
      yaml["profile"]["availability"] = "employed"
      yaml["experiences"].first["roles"].first.delete("end")
      allow(YAML).to receive(:safe_load_file).and_return(yaml)
    end

    it "imports it, as the file's current Role is imported first" do
      expect(described_class.call).to contain_exactly("Profile", "Experience", "Education")
      expect(Profile.instance).to be_employed
    end
  end

  it "never adds to Experiences the Owner already has" do
    create(:experience, company: "Edited")

    expect(described_class.call).to eq(%w[Profile Education])
    expect(Experience.pluck(:company)).to eq([ "Edited" ])
  end

  context "when an Experience has different numbers of English and Polish bullets" do
    before do
      yaml["experiences"].second["bullets_pl"].pop
      allow(YAML).to receive(:safe_load_file).and_return(yaml)
    end

    it "stops with an error naming the company, and imports nothing" do
      company = yaml["experiences"].second["company"]

      expect { described_class.call }
        .to raise_error(described_class::Error, /\AExperience at #{Regexp.escape(company)} has \d+ English and \d+ Polish bullets/)
      expect([ Profile, Experience, Role, Bullet, Education ].map(&:count)).to all(eq(0))
    end
  end

  it "never adds to Education the Owner has edited" do
    create(:education, degree_en: "Edited")

    expect(described_class.call).not_to include("Education")
    expect(Education.pluck(:degree_en)).to eq([ "Edited" ])
  end

  it "never overwrites a Profile the Owner has edited" do
    create(:profile, first_name: "Edited")

    described_class.call

    expect(Profile.instance.first_name).to eq("Edited")
    expect(Link.count).to eq(0)
  end
end
