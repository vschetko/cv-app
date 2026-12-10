require "rails_helper"

RSpec.describe "The Experience imported from db/seeds/cv.yml", type: :system do
  let(:data) { YAML.safe_load_file(BaseCv::Import::SEED_PATH).fetch("experiences") }

  def month(value, locale) = I18n.l(Date.strptime(value.to_s, "%Y-%m"), format: :month_year, locale:)

  it "shows the same Experience section in English and Polish as the file did" do
    { "/" => "en", "/pl" => "pl" }.each do |path, locale|
      visit path

      cards = all("section[aria-labelledby=experience] article.cv-card")
      expect(cards.size).to eq(data.size)
      cards.zip(data).each do |card, experience|
        expect(card).to have_css("h3", exact_text: "#{experience["company"]} · #{experience["location_#{locale}"]}")
        roles = experience["roles"].map do |role|
          to = role["end"] ? month(role["end"], locale) : I18n.t("cv.present", locale:)
          "#{role["title"]} #{month(role["start"], locale)} – #{to}"
        end
        expect(card.all(".cv-role").map(&:text)).to eq(roles)
        expect(card.all(".cv-bullets li").map(&:text)).to eq(experience["bullets_#{locale}"].map(&:squish))
      end
    end
  end
end
