require "rails_helper"

RSpec.describe Profile do
  subject(:profile) { build(:profile) }

  it "is valid with the English fields, the names and the email" do
    expect(profile).to be_valid
  end

  %i[first_name last_name email headline_en location_en work_setup_en summary_en meta_description_en].each do |field|
    it "needs #{field}" do
      profile.public_send("#{field}=", " ")

      expect(profile).not_to be_valid
      expect(profile.errors).to include(field)
    end
  end

  it "leaves the Polish fields optional" do
    profile.assign_attributes(headline_pl: "", location_pl: nil, work_setup_pl: "", summary_pl: nil, meta_description_pl: "")

    expect(profile).to be_valid
  end

  it "needs a real email address, kept in lower case without spaces" do
    profile.email = " Ada@Example.COM "
    expect(profile).to be_valid
    expect(profile.email).to eq("ada@example.com")

    profile.email = "ada at example.com"
    expect(profile).not_to be_valid
  end

  it "accepts only the three Availability states" do
    profile.availability = "busy"

    expect(profile).not_to be_valid
    expect(profile.errors).to include(:availability)
  end

  it "joins the first and last name" do
    expect(profile.name).to eq("Ada Lovelace")
  end

  it "reads the translated fields in the current locale, falling back to English" do
    profile.assign_attributes(headline_pl: "Inżynierka", location_pl: "")

    I18n.with_locale(:pl) do
      expect(profile.headline).to eq("Inżynierka")
      expect(profile.location).to eq("London")
    end
  end

  describe "Employed" do
    it "can be chosen while a current Role exists" do
      allow(BaseCv).to receive(:current_role).and_return(BaseCv::Role.new(title: "Lead", start_on: Date.new(2026, 1), end_on: nil))
      profile.availability = "employed"

      expect(profile).to be_valid
    end

    it "can't be chosen without a current Role" do
      allow(BaseCv).to receive(:current_role).and_return(nil)
      profile.availability = "employed"

      expect(profile).not_to be_valid
      expect(profile.errors.full_messages).to include("Availability can be Employed only while a current Role exists")
    end

    it "doesn't block other edits once the current Role has ended" do
      profile.save!
      profile.update_column(:availability, "employed")
      allow(BaseCv).to receive(:current_role).and_return(nil)

      expect(profile.update(headline_en: "Lead engineer")).to be(true)
    end
  end

  it "exists only once" do
    create(:profile)

    expect { create(:profile) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "lists its Links in order and removes them with it" do
    profile.save!
    second = create(:link, profile:, position: 2)
    first = create(:link, profile:, position: 1)

    expect(profile.reload.links).to eq([ first, second ])
    expect { profile.destroy }.to change(Link, :count).by(-2)
  end
end
