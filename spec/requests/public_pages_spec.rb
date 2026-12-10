require "rails_helper"

RSpec.describe "Public pages", type: :request do
  before { %w[en pl].each { CvPdf.path(_1).write("%PDF-#{_1}") } }

  %w[/ /pl /cv.pdf /pl/cv.pdf /sitemap.xml].each do |path|
    it "answers #{path} without a session and sets no cookie" do
      get path

      expect(response).to have_http_status(:ok)
      expect(response.headers["Set-Cookie"]).to be_blank
    end
  end
end
