require "rails_helper"

RSpec.describe "Projects imported from db/seeds/cv.yml", type: :system do
  let(:projects) { YAML.safe_load_file(BaseCv::Import::SEED_PATH).fetch("projects") }

  def split(line) = line.split(/[,·](?![^()]*\))/).map(&:strip).reject(&:empty?)
  def text(project, field, locale) = project["#{field}_#{locale}"].presence || project["#{field}_en"]

  it "shows the same Projects in English and Polish as the file did" do
    { "/" => "en", "/pl" => "pl" }.each do |path, locale|
      visit path

      within "section[aria-labelledby=projects]" do
        expect(all("article").map { |card|
          [ card.find("h3").text.squish, card.find(".cv-project-description").text, card.all(".cv-chip").map(&:text),
            card.first("a.cv-project-repo", minimum: 0)&.[](:href) ]
        }).to eq(projects.map { |project|
          [ [ text(project, "name", locale), (text(project, "context", locale)&.then { "· #{_1}" }) ].compact.join(" "),
            text(project, "description", locale), split(project["stack"]), project["url"] ]
        })
      end
    end
  end
end
