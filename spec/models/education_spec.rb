require "rails_helper"

RSpec.describe Education do
  subject(:education) { build(:education) }

  it "is valid with the English text and both years" do
    expect(education).to be_valid
  end

  %i[degree_en school_en start_year end_year].each do |field|
    it "needs #{field}" do
      education.public_send("#{field}=", " ")

      expect(education).not_to be_valid
      expect(education.errors).to include(field)
    end
  end

  it "leaves the Polish text optional and falls back to English" do
    education.assign_attributes(degree_pl: "", school_pl: "Uniwersytet Londyński")

    expect(education).to be_valid
    I18n.with_locale(:pl) do
      expect(education.degree).to eq("Master of Mathematics")
      expect(education.school).to eq("Uniwersytet Londyński")
    end
  end

  it "needs whole years in a sensible range" do
    education.start_year = "1899"
    education.end_year = "2000.5"

    expect(education).not_to be_valid
    expect(education.errors).to include(:start_year, :end_year)
  end

  it "refuses an end year before the start year, also in the database" do
    education.assign_attributes(start_year: 2010, end_year: 2009)

    expect(education).not_to be_valid
    expect(education.errors[:end_year]).to eq([ "can't be before the start year" ])
    expect { education.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /CHECK constraint/)
  end

  it "accepts a degree finished within the year it started" do
    education.assign_attributes(start_year: 2010, end_year: 2010)

    expect(education).to be_valid
  end

  it "lists the newest first, by end year and then start year" do
    older = create(:education, start_year: 2005, end_year: 2009)
    newest = create(:education, start_year: 2010, end_year: 2015)
    shorter = create(:education, start_year: 2012, end_year: 2015)

    expect(described_class.newest_first).to eq([ shorter, newest, older ])
  end
end
