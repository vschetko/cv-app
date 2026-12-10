require "rails_helper"

RSpec.describe BaseCv::Snapshot::Diff do
  before { BaseCv::Import.call }

  let!(:before_change) { BaseCv::Snapshot.capture }

  def diff = described_class.new(before_change, BaseCv::Snapshot.capture)

  it "finds nothing when nothing changed" do
    expect(diff).to be_empty
  end

  it "names each changed field with its section, item and language" do
    Profile.instance.update!(headline_pl: "Inżynier")
    Experience.newest_first.first.roles.first.update!(title: "Principal Engineer")

    expect(diff.changes.map(&:label)).to contain_exactly(
      "Profile: Headline (PL)",
      "Experience · AirHelp · Role Product Engineer (Ruby on Rails): Title"
    )
    expect(diff.changes.find { it.field == "Title" }).to have_attributes(before: "Product Engineer (Ruby on Rails)", after: "Principal Engineer")
  end

  it "tells added items from removed ones" do
    group = SkillGroup.ordered.first
    group.skills.first.destroy!
    create(:skill, skill_group: group, name_en: "Elixir")

    expect(diff.changes.map { [ it.kind, it.item ] }).to contain_exactly(
      [ :removed, "#{group.name_en} · Skill Ruby" ], [ :added, "#{group.name_en} · Skill Elixir" ]
    )
  end

  it "sums up the first three changes and counts the rest" do
    Language.ordered.each { it.update!(name_pl: "#{it.name_en}!") }

    expect(diff.summary).to eq("Languages · English: Name (PL); Languages · Polish: Name (PL); " \
      "Languages · Ukrainian: Name (PL); and 1 more")
  end

  it "sums up the first Revision as the import" do
    expect(described_class.new(nil, before_change).summary).to eq("Imported the Base CV")
  end
end
