require "rails_helper"

RSpec.describe Bullet do
  subject(:bullet) { build(:bullet) }

  it "is valid with English text and a position" do
    expect(bullet).to be_valid
  end

  it "needs English text" do
    bullet.text_en = " "

    expect(bullet).not_to be_valid
    expect(bullet.errors).to include(:text_en)
  end

  it "needs a whole-number position" do
    bullet.position = 1.5

    expect(bullet).not_to be_valid
  end

  it "reads the text in the current locale, falling back to English when Polish is blank" do
    bullet.text_pl = "Zbudowałem silnik."
    I18n.with_locale(:pl) { expect(bullet.text).to eq("Zbudowałem silnik.") }

    bullet.text_pl = nil
    I18n.with_locale(:pl) { expect(bullet.text).to eq("Built the engine.") }
  end
end
