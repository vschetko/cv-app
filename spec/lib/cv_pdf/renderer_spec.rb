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

  it "prints every page it can, then raises the first page's error" do
    renderer = described_class.new
    page = instance_double(Ferrum::Page, command: nil, execute: nil, evaluate: true)
    statuses = { "http://app/" => 200, "http://app/?for=acme" => 500, "http://app/pl" => 200 }
    status = nil
    allow(page).to receive(:go_to) { |url| status = statuses.fetch(url) }
    allow(page).to receive(:network) { instance_double(Ferrum::Network, status:) }
    allow(page).to receive(:pdf) { |path:, **| File.write(path, "%PDF") }
    allow(renderer).to receive(:serve).and_yield("http://app")
    allow(renderer).to receive(:browse).and_yield(page)

    Dir.mktmpdir do |directory|
      pages = { "en" => "/", "variants/1/en" => "/?for=acme", "pl" => "/pl" }
      expect { renderer.render(directory, pages) }.to raise_error("variants/1/en answered 500")
      expect(Dir.glob("**/*.pdf", base: directory)).to contain_exactly("en.pdf", "pl.pdf")
    end
  end
end
