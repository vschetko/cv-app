require "rails_helper"

RSpec.describe CvHelper, type: :helper do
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
