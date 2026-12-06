require "rails_helper"

RSpec.describe CvHelper, type: :helper do
  describe "#cv_section_heading" do
    it "renders the section title with the path ../ before it, kept out of its text" do
      html = Capybara.string(helper.cv_section_heading("skills"))

      expect(html).to have_css("h2#skills", exact_text: "Skills")
      expect(html.all('h2 > span.cv-path[aria-hidden="true"] > span.cv-char').map { _1["data-char"] }.join).to eq("../")
    end
  end

  describe "#cv_item_path" do
    it "names the section like a folder" do
      paths = %w[skills experience projects education languages].map do |section|
        Capybara.string(helper.cv_item_path(section)).all("span.cv-char").map { _1["data-char"] }.join
      end

      expect(paths).to eq(%w[../skl/ ../exp/ ../prj/ ../edu/ ../lang/])
    end
  end

  describe "#cv_skill_items" do
    it "splits a skills line at commas and middle dots" do
      expect(helper.cv_skill_items("Ruby, Go · SQL")).to eq(%w[Ruby Go SQL])
    end

    it "keeps lists in parentheses together" do
      expect(helper.cv_skill_items("AWS (EC2, S3), Docker · Hotwire (Turbo, Stimulus)"))
        .to eq([ "AWS (EC2, S3)", "Docker", "Hotwire (Turbo, Stimulus)" ])
    end
  end
end
