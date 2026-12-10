require "rails_helper"

RSpec.describe Experience do
  include ActiveSupport::Testing::TimeHelpers

  subject(:experience) { build(:experience) }

  it "is valid with a company and an English location" do
    expect(experience).to be_valid
  end

  %i[company location_en].each do |field|
    it "needs #{field}" do
      experience.public_send("#{field}=", " ")

      expect(experience).not_to be_valid
      expect(experience.errors).to include(field)
    end
  end

  it "reads the location in the current locale, falling back to English" do
    experience.location_pl = "Zdalnie"
    I18n.with_locale(:pl) { expect(experience.location).to eq("Zdalnie") }

    experience.location_pl = ""
    I18n.with_locale(:pl) { expect(experience.location).to eq("Remote") }
  end

  it "lists its Roles newest first and its bullets in the Owner's order, and removes them with it" do
    experience.save!
    older = create(:role, experience:, start_on: Date.new(2018, 1), end_on: Date.new(2020, 2))
    newer = create(:role, experience:, start_on: Date.new(2020, 3), end_on: nil)
    second = create(:bullet, experience:, position: 2)
    first = create(:bullet, experience:, position: 1)

    expect(experience.reload.roles).to eq([ newer, older ])
    expect(experience.bullets).to eq([ first, second ])
    expect { experience.destroy }.to change(Role, :count).by(-2).and change(Bullet, :count).by(-2)
  end

  it "allows at most one current Role" do
    experience.roles.build(title: "Lead", start_on: "2024-01")
    experience.roles.build(title: "Engineer", start_on: "2022-01")

    expect(experience).not_to be_valid
    expect(experience.errors.full_messages).to include("Only one Role can be current: give the others an end month")

    experience.roles.last.end_on = "2023-12"
    expect(experience).to be_valid
  end

  it "doesn't count a current Role that is being removed" do
    experience.save!
    current = create(:role, experience:, end_on: nil)
    experience.reload

    expect(experience.update(roles_attributes: [ { id: current.id, _destroy: "1" }, { title: "Lead", start_on: "2025-01" } ])).to be(true)
    expect(experience.roles.pluck(:title)).to eq([ "Lead" ])
  end

  it "may have no Roles yet" do
    experience.save!

    expect(experience.roles).to be_empty
  end

  it "lists Experiences by their newest Role, newest first, with those without Roles before them" do
    old = create(:experience, company: "Old")
    create(:role, experience: old, start_on: Date.new(2016, 3), end_on: Date.new(2016, 12))
    recent = create(:experience, company: "Recent")
    create(:role, experience: recent, start_on: Date.new(2017, 4), end_on: Date.new(2017, 12))
    create(:role, experience: recent, start_on: Date.new(2023, 6), end_on: nil)
    middle = create(:experience, company: "Middle")
    create(:role, experience: middle, start_on: Date.new(2020, 1), end_on: Date.new(2022, 1))
    draft = create(:experience, company: "Draft")

    expect(described_class.newest_first).to eq([ draft, recent, middle, old ])
  end

  it "moves its change time when a Role or bullet is added, edited or removed" do
    experience.save!
    role = bullet = nil

    travel_to(Time.zone.parse("2027-01-02")) { role = create(:role, experience:) }
    expect(experience.reload.updated_at.to_date).to eq(Date.new(2027, 1, 2))

    travel_to(Time.zone.parse("2027-01-03")) { bullet = create(:bullet, experience:) }
    expect(experience.reload.updated_at.to_date).to eq(Date.new(2027, 1, 3))

    travel_to(Time.zone.parse("2027-01-04")) { bullet.update!(text_en: "Ran the engine.") }
    expect(experience.reload.updated_at.to_date).to eq(Date.new(2027, 1, 4))

    travel_to(Time.zone.parse("2027-01-05")) { role.destroy! }
    expect(experience.reload.updated_at.to_date).to eq(Date.new(2027, 1, 5))
  end
end
