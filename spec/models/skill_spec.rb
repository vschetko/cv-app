require "rails_helper"

RSpec.describe Skill do
  subject(:skill) { build(:skill) }

  it "is valid with an English name and a position" do
    expect(skill).to be_valid
  end

  it "needs an English name" do
    skill.name_en = " "

    expect(skill).not_to be_valid
    expect(skill.errors).to include(:name_en)
  end

  it "needs a whole-number position" do
    skill.position = 1.5

    expect(skill).not_to be_valid
  end

  it "reads the name in the current locale, falling back to English when Polish is blank" do
    skill.name_en = "microservices"
    skill.name_pl = "mikroserwisy"
    I18n.with_locale(:pl) { expect(skill.name).to eq("mikroserwisy") }

    skill.name_pl = nil
    I18n.with_locale(:pl) { expect(skill.name).to eq("microservices") }
  end
end
