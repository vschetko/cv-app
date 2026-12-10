require "rails_helper"

RSpec.describe SkillGroup do
  include ActiveSupport::Testing::TimeHelpers

  subject(:group) { build(:skill_group) }

  it "is valid with an English name, a position and a Skill" do
    expect(group).to be_valid
  end

  it "needs an English name" do
    group.name_en = " "

    expect(group).not_to be_valid
    expect(group.errors).to include(:name_en)
  end

  it "needs a whole-number position" do
    group.position = nil

    expect(group).not_to be_valid
    expect(group.errors).to include(:position)
  end

  it "needs at least one Skill that isn't being removed" do
    group.save!
    group.skills.each(&:mark_for_destruction)

    expect(group).not_to be_valid
    expect(group.errors.full_messages).to eq([ "Add at least one Skill, or remove the group" ])
  end

  it "reads the name in the current locale, falling back to English" do
    group.name_en = "Data"
    group.name_pl = "Dane"
    I18n.with_locale(:pl) { expect(group.name).to eq("Dane") }

    group.name_pl = ""
    I18n.with_locale(:pl) { expect(group.name).to eq("Data") }
  end

  it "lists the groups and their Skills in the Owner's order, and removes the Skills with the group" do
    second = create(:skill_group, position: 2)
    first = create(:skill_group, position: 1)
    late = create(:skill, skill_group: first, name_en: "dbt", position: 5)
    early = create(:skill, skill_group: first, name_en: "Redis", position: 1)

    expect(described_class.ordered).to eq([ first, second ])
    expect(first.reload.skills.map(&:name_en)).to eq([ "PostgreSQL", "Redis", "dbt" ])
    expect(first.skills).to eq([ first.skills.first, early, late ])
    expect { first.destroy }.to change(Skill, :count).by(-3)
  end

  it "moves its change time when a Skill changes" do
    group.save!

    travel_to(Time.zone.parse("2026-04-07 12:00")) { group.skills.first.update!(name_pl: "Postgres") }

    expect(group.reload.updated_at.to_date).to eq(Date.new(2026, 4, 7))
  end
end
