require "rails_helper"

RSpec.describe "The Profile imported from db/seeds/cv.yml", type: :system do
  let(:data) { YAML.safe_load_file(BaseCv::Import::SEED_PATH).fetch("profile") }

  it "shows the same header in English and Polish as the file did" do
    { "/" => "en", "/pl" => "pl" }.each do |path, locale|
      visit path

      within "header.cv-sidebar" do
        expect(page).to have_css("h1", exact_text: "#{data["first_name"]} #{data["last_name"]}")
        expect(page).to have_css(".cv-headline", exact_text: data["headline_#{locale}"])
        expect(page).to have_css(".cv-location", exact_text: "#{data["location_#{locale}"]} · #{data["work_setup_#{locale}"]}")
        expect(page).to have_css(".cv-availability.cv-availability-open", exact_text: I18n.t("cv.availability.open_to_work", locale:))
        data["links"].each do |link|
          expect(page).to have_link(href: link["url"], text: "#{link["label"]}: #{link["display"]}")
        end
      end
      expect(page).to have_css(".cv-summary", exact_text: data["summary_#{locale}"].squish)
      expect(page).to have_css("meta[name=description][content='#{data["meta_description_#{locale}"]}']", visible: :all)
    end
  end
end
