require "rails_helper"

RSpec.describe Translated do
  let(:model) do
    Class.new do
      include ActiveModel::Model
      include Translated

      attr_accessor :title_en, :title_pl

      translates :title
    end
  end

  it "reads the field in the current locale" do
    record = model.new(title_en: "Engineer", title_pl: "Inżynier")

    expect(record.title).to eq("Engineer")
    I18n.with_locale(:pl) { expect(record.title).to eq("Inżynier") }
  end

  [ nil, "", "  " ].each do |blank|
    it "falls back to English when the Polish value is #{blank.inspect}" do
      record = model.new(title_en: "Engineer", title_pl: blank)

      I18n.with_locale(:pl) { expect(record.title).to eq("Engineer") }
    end
  end
end
