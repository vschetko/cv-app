require "rails_helper"

RSpec.describe "Public pages", type: :request do
  let(:directory) { Pathname(Dir.mktmpdir) }

  before do
    stub_const("CvPdf::DIRECTORY", directory)
    %w[en pl].each { directory.join("#{_1}.pdf").write("%PDF-#{_1}") }
  end

  after { FileUtils.remove_entry(directory) }

  %w[/ /pl /cv.pdf /pl/cv.pdf /sitemap.xml].each do |path|
    it "answers #{path} without a session and sets no cookie" do
      get path

      expect(response).to have_http_status(:ok)
      expect(response.headers["Set-Cookie"]).to be_blank
    end
  end
end
