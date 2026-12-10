require "rails_helper"

RSpec::Matchers.define_negated_matcher :not_change, :change
RSpec::Matchers.define_negated_matcher :not_have_enqueued_job, :have_enqueued_job

RSpec.describe Revision do
  include ActiveJob::TestHelper

  before { BaseCv::Import.call }

  let(:profile) { Profile.instance }

  it "is recorded first by the import, with the seed's date, and doesn't render the PDF for it" do
    described_class.delete_all
    BaseCv::ImportedSection.delete_all
    expect { BaseCv::Import.call }.to change(described_class, :count).by(1).and not_have_enqueued_job(CvPdfJob)

    expect(described_class.last).to have_attributes(summary: "Imported the Base CV", created_at: Time.zone.parse(YAML.safe_load_file(BaseCv::Import::SEED_PATH).fetch("updated")))
  end

  it "records one Revision for a save that changes the CV, and renders the PDF" do
    expect { described_class.record { profile.update(headline_en: "Staff Engineer") } }
      .to change(described_class, :count).by(1).and have_enqueued_job(CvPdfJob)

    expect(described_class.newest_first.first.summary).to eq("Profile: Headline (EN)")
  end

  it "records nothing when the save fails or changes nothing" do
    expect { described_class.record { profile.update(headline_en: "") } }.not_to change(described_class, :count)
    expect { described_class.record { profile.update(headline_en: profile.headline_en) } }
      .to not_change(described_class, :count).and not_have_enqueued_job(CvPdfJob)
  end

  it "undoes the change when the Revision can't be recorded" do
    allow(described_class).to receive(:create!).and_raise(ActiveRecord::RecordInvalid)

    expect { described_class.record { profile.update(headline_en: "Staff Engineer") } }.to raise_error(ActiveRecord::RecordInvalid)
    expect(profile.reload.headline_en).not_to eq("Staff Engineer")
  end

  it "restores an earlier Revision as a new one, which can be restored in turn" do
    original = profile.headline_en
    first = described_class.newest_first.first
    described_class.record { profile.update(headline_en: "Staff Engineer") }
    changed = described_class.newest_first.first

    expect { described_class.restore(first) }.to change(described_class, :count).by(1).and have_enqueued_job(CvPdfJob)
    expect(profile.reload.headline_en).to eq(original)
    expect(described_class.newest_first.first).to have_attributes(restored_from: first, summary: "Profile: Headline (EN)")

    described_class.restore(changed)
    expect(profile.reload.headline_en).to eq("Staff Engineer")
  end

  it "records nothing when the CV already matches the Revision restored" do
    expect(described_class.restore(described_class.newest_first.first)).to be_nil
  end
end
