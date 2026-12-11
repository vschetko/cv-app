require "rails_helper"

RSpec.describe BaseCv::Snapshot do
  let(:fixture) { JSON.parse(file_fixture("revisions/snapshot_format_1.json").read) }

  before { BaseCv::Import.call }

  def change_everything
    Profile.instance.update!(headline_en: "Staff Engineer", availability: "open_to_offers")
    Profile.instance.links.first.destroy!
    create(:link, profile: Profile.instance, label: "Mastodon", position: 9)
    experience = Experience.newest_first.first
    experience.roles.first.update!(title: "Principal Engineer")
    experience.bullets.first.update!(text_pl: "Zmienione")
    experience.bullets.last.destroy!
    Experience.newest_first.last.destroy!
    create(:experience, company: "Acme").tap { create(:role, experience: it) }
    Education.first.update!(school_en: "Somewhere else")
    SkillGroup.first.skills.first.update!(name_en: "Ruby 4")
    SkillGroup.last.destroy!
    create(:skill_group, name_en: "New group").tap { create(:skill, skill_group: it) }
    Language.first.update!(level: "c2")
    Language.last.destroy!
    Project.first.stack_items.first.destroy!
    Project.last.update!(url: "https://example.com")
    create(:project, name_en: "New project")
  end

  it "covers every table of the Base CV" do
    other_tables = %w[users sessions revisions base_cv_imported_sections variants variant_choices variant_visits schema_migrations ar_internal_metadata]
    expect(described_class.models.map(&:table_name)).to match_array(ActiveRecord::Base.connection.tables - other_tables)
  end

  it "keeps every column of each record, apart from timestamps and the link to its parent" do
    snapshot = described_class.capture
    described_class::SECTIONS.each do |key, section|
      parent = snapshot.fetch(key).first
      expect(parent.keys - section[:children].keys)
        .to match_array(section[:model].constantize.column_names - %w[created_at updated_at singleton])
      section[:children].each do |association, child_model|
        expect(parent.fetch(association).first.keys)
          .to match_array(child_model.constantize.column_names - %w[created_at updated_at] - [ "#{section[:model].underscore}_id" ])
      end
    end
  end

  it "restores every section exactly as it was, with the same ids" do
    snapshot = described_class.capture
    change_everything
    expect(described_class.capture).not_to eq(snapshot)

    described_class.restore(snapshot)

    expect(described_class.capture).to eq(snapshot)
  end

  it "restores a snapshot written in format 1" do
    change_everything

    described_class.restore(fixture)

    expect(described_class.capture.except("format")).to eq(described_class.upgrade(fixture).except("format"))
    expect(Profile.instance.headline_en).to eq(fixture["profile"].first["headline_en"])
  end

  it "refuses a snapshot from a newer format" do
    expect { described_class.upgrade(fixture.merge("format" => described_class::FORMAT + 1)) }
      .to raise_error(described_class::Error, /newer/)
  end
end
