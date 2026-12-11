require "rails_helper"

RSpec.describe VariantCv do
  include ActiveSupport::Testing::TimeHelpers

  subject(:cv) { described_class.new(base_cv, variant) }

  let(:base_cv) { BaseCv.new(profile:) }
  let(:profile) { create(:profile, summary_pl: "Polskie podsumowanie") }
  let(:variant) { create(:variant, company: "Acme Corp") }

  before do
    experience = create(:experience, company: "Analytical Engines")
    create(:role, experience:, title: "Lead", start_on: Date.new(2020, 3), end_on: nil)
    create(:language, name_en: "English", level: "native", position: 1)
  end

  it "shows the Base CV where the Variant changes nothing" do
    expect(cv.profile).to eq(base_cv.profile)
    expect(cv.summary).to eq("English summary")
    expect(cv.sections).to eq(base_cv.sections)
    expect(cv.experiences).to eq(base_cv.experiences)
    expect(cv.updated_on).to eq(base_cv.updated_on)
  end

  it "replaces the summary, in the current locale, falling back to English and then to the Base CV's" do
    variant.update!(summary_en: "Tailored for Acme.")
    expect(cv.summary).to eq("Tailored for Acme.")
    I18n.with_locale(:pl) { expect(cv.summary).to eq("Tailored for Acme.") }

    variant.update!(summary_en: "", summary_pl: "Dla Acme.")
    expect(cv.summary).to eq("English summary")
    I18n.with_locale(:pl) { expect(cv.summary).to eq("Dla Acme.") }
  end

  it "adds the Why section right after the summary, only when it has a note" do
    expect(described_class.new(base_cv, variant).sections).not_to include("why")

    variant.update!(why_en: "Because of the trains.")

    expect(cv.why).to eq("Because of the trains.")
    expect(cv.company).to eq("Acme Corp")
    expect(cv.sections).to eq(%w[summary why experience languages])
  end

  it "replaces the email and adds a phone number, keeping the rest of the Profile" do
    variant.update!(email: "ada+acme@example.com", phone: "+48 (71) 600-100")

    expect(cv.profile).to have_attributes(email: "ada+acme@example.com", email_user: "ada+acme", phone: "+48 (71) 600-100",
      phone_uri: "tel:+4871600100", name: "Ada Lovelace", availability: base_cv.profile.availability)
    expect(base_cv.profile.phone).to be_nil
  end

  it "dates the CV by the later of the Base CV's date and the Variant's last change" do
    travel_to(Time.zone.parse("2027-03-04 10:00")) { variant.touch }
    expect(cv.updated_on).to eq(Date.new(2027, 3, 4))

    travel_to(Time.zone.parse("2020-01-01 10:00")) { variant.touch }
    expect(described_class.new(base_cv, variant).updated_on).to eq(base_cv.updated_on)
  end

  it "keeps the current job from the Base CV" do
    expect(cv.current_role.title).to eq("Lead")
    expect(cv.current_experience.company).to eq("Analytical Engines")
  end
end
