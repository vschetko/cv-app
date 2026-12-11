require "rails_helper"
require "net/http"

RSpec.describe CvPdf::Renderer do
  it "marks its own requests to the app, in a way no visitor can" do
    seen = []
    app = ->(env) { seen << env["cv_pdf.renderer"]; [ 200, {}, [ "ok" ] ] }

    described_class.new(app:).send(:serve) do |base_url|
      Net::HTTP.get(URI("#{base_url}/"), { "Cv-Pdf-Renderer" => "false" })
    end

    expect(seen).to eq([ true ])
  end
end
