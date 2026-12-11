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

  describe "#render" do
    subject(:renderer) { described_class.new }

    let(:page) { instance_double(Ferrum::Page, command: nil, execute: nil) }
    let(:statuses) { Hash.new(200) }
    let(:variant_pages) { [ "http://app/?for=acme", "http://app/pl?for=acme" ] }

    before do
      url = nil
      allow(page).to receive(:go_to) { |to| url = to }
      allow(page).to receive(:network) { instance_double(Ferrum::Network, status: statuses[url]) }
      allow(page).to receive(:evaluate).with(described_class::READY).and_return(true)
      allow(page).to receive(:evaluate).with(described_class::VARIANT_PAGE) { variant_pages.include?(url) }
      allow(page).to receive(:pdf) { |path:, **| File.write(path, "%PDF") }
      allow(renderer).to receive(:serve).and_yield("http://app")
      allow(renderer).to receive(:browse).and_yield(page)
    end

    def render(pages)
      Dir.mktmpdir do |directory|
        FileUtils.mkdir_p(File.join(directory, "variants/1"))
        FileUtils.touch(directory, mtime: 1.hour.ago.to_time)
        yield -> { renderer.render(directory, pages) }
        [ Dir.glob("**/*.pdf", base: directory), File.mtime(directory) ]
      end
    end

    it "prints each page, keeping its directory's time at the last page so it isn't taken for abandoned" do
      files, mtime = render("variants/1/en" => "/?for=acme", "variants/1/pl" => "/pl?for=acme") { |run| run.call }

      expect(files).to contain_exactly("variants/1/en.pdf", "variants/1/pl.pdf")
      expect(mtime).to be > 1.minute.ago
    end

    it "keeps its directory's time fresh while pages fail" do
      statuses["http://app/"] = 500

      _, mtime = render("en" => "/") { |run| expect { run.call }.to raise_error("en answered 500") }

      expect(mtime).to be > 1.minute.ago
    end

    it "prints every page it can, then raises the first page's error" do
      statuses["http://app/?for=acme"] = 500

      files, = render("en" => "/", "variants/1/en" => "/?for=acme", "pl" => "/pl") do |run|
        expect { run.call }.to raise_error("variants/1/en answered 500")
      end

      expect(files).to contain_exactly("en.pdf", "pl.pdf")
    end

    it "fails a Variant's page that shows the Base CV, as after a new link or a deletion during the render" do
      files, = render("en" => "/", "variants/1/en" => "/?for=acme", "variants/2/en" => "/?for=gone") do |run|
        expect { run.call }.to raise_error("variants/2/en isn't a Variant page")
      end

      expect(files).to contain_exactly("en.pdf", "variants/1/en.pdf")
    end
  end
end
