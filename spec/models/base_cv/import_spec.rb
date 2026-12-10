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

  it "keeps the file's date as the imported rows' change time" do
    described_class.call

    changed_at = Time.zone.parse(yaml.fetch("updated"))
    expect(Profile.instance).to have_attributes(created_at: changed_at, updated_at: changed_at)
    expect(Link.pluck(:updated_at).uniq).to eq([ changed_at ])
  end

  it "changes nothing when run again" do
    described_class.call

    expect { expect(described_class.call).to eq([]) }
      .not_to(change { [ Profile.pluck(:id, :updated_at), Link.pluck(:id, :updated_at) ] })
  end

  it "never overwrites a Profile the Owner has edited" do
    create(:profile, first_name: "Edited")

    described_class.call

    expect(Profile.instance.first_name).to eq("Edited")
    expect(Link.count).to eq(0)
  end
end
