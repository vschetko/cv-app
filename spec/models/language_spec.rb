require "rails_helper"

RSpec.describe Language do
  subject(:language) { build(:language) }

  it "is valid with an English name, a level and a position" do
    expect(language).to be_valid
  end

  %i[name_en level position].each do |field|
    it "needs #{field}" do
      language.public_send("#{field}=", nil)

      expect(language).not_to be_valid
      expect(language.errors).to include(field)
    end
  end

  it "leaves the Polish name optional and falls back to English" do
    language.name_pl = ""

    expect(language).to be_valid
    I18n.with_locale(:pl) { expect(language.name).to eq("German") }
    language.name_pl = "niemiecki"
    I18n.with_locale(:pl) { expect(language.name).to eq("niemiecki") }
  end

  it "takes a level only from the list, also in the database" do
    language.level = "C1"

    expect(language).not_to be_valid
    expect(language.errors[:level]).to eq([ "is not included in the list" ])
    expect { language.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /CHECK constraint/)
  end

  it "words every level in both locales" do
    wording = { en: %w[A1 A2 B1 B2 C1 C2 native], pl: %w[A1 A2 B1 B2 C1 C2 ojczysty] }

    wording.each do |locale, expected|
      I18n.with_locale(locale) do
        expect(described_class::LEVELS.map { build(:language, level: _1).level_name }).to eq(expected)
      end
    end
  end

  it "lists the Languages in the Owner's order" do
    second = create(:language, position: 1)
    first = create(:language, position: 0)

    expect(described_class.ordered).to eq([ first, second ])
  end
end
