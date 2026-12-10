require "rails_helper"

RSpec.describe "Languages imported from db/seeds/cv.yml", type: :system do
  it "shows the same section in English and Polish as the file did" do
    {
      "/" => [ "English: C1", "Polish: B2", "Ukrainian: native", "Russian: native" ],
      "/pl" => [ "angielski: C1", "polski: B2", "ukraiński: ojczysty", "rosyjski: ojczysty" ]
    }.each do |path, chips|
      visit path

      within "section[aria-labelledby=languages]" do
        expect(all(".cv-chip").map(&:text)).to eq(chips)
      end
    end
  end
end
