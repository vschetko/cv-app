require "rails_helper"

RSpec.describe VariantVisit do
  it "records the locale, whether it was the CV PDF and when, for a Variant" do
    visit = create(:variant).visits.create!(locale: "pl", pdf: true)

    expect(visit.reload).to have_attributes(locale: "pl", pdf: true, created_at: be_present)
    expect(described_class.column_names).to contain_exactly("id", "variant_id", "locale", "pdf", "created_at")
  end
end
