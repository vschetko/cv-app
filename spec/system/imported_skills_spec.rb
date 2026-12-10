require "rails_helper"

RSpec.describe "Skills imported from db/seeds/cv.yml", type: :system do
  let(:groups) { YAML.safe_load_file(BaseCv::Import::SEED_PATH).fetch("skills") }

  def split(line) = line.split(/[,·](?![^()]*\))/).map(&:strip).reject(&:empty?)

  it "shows the same groups and chips in English and Polish as the file did" do
    { "/" => "en", "/pl" => "pl" }.each do |path, locale|
      visit path

      within "section[aria-labelledby=skills]" do
        expect(all(".cv-skills > div").map { |group| [ group.find("dt").text, group.all(".cv-chip").map(&:text) ] })
          .to eq(groups.map { |group|
            [ group["group_#{locale}"].presence || group["group_en"], split(group["items_#{locale}"].presence || group["items_en"]) ]
          })
      end
    end
  end
end
