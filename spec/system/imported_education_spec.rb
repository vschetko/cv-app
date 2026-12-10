require "rails_helper"

RSpec.describe "Education imported from db/seeds/cv.yml", type: :system do
  let(:entries) { YAML.safe_load_file(BaseCv::Import::SEED_PATH).fetch("education") }

  it "shows the same section in English and Polish as the file did" do
    { "/" => "en", "/pl" => "pl" }.each do |path, locale|
      visit path

      within "section[aria-labelledby=education]" do
        expect(all(".cv-role").map(&:text)).to eq(entries.map { |entry|
          "#{entry["degree_#{locale}"]}, #{entry["school_#{locale}"]} #{entry["start"]} – #{entry["end"]}"
        })
      end
    end
  end
end
