require "rails_helper"

RSpec.describe CvPdfJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:renderer) { instance_double(CvPdf::Renderer) }
  let(:renders) { [] }

  before do
    allow(CvPdf::Renderer).to receive(:new).and_return(renderer)
    allow(renderer).to receive(:render) do |directory, pages|
      renders << directory
      pages.each_key do |key|
        FileUtils.mkdir_p(File.dirname(File.join(directory, key)))
        File.write(File.join(directory, "#{key}.pdf"), "%PDF-#{key}-#{renders.size}")
      end
    end
  end

  def metadata = JSON.parse(CvPdf::DIRECTORY.join("render.json").read)

  it "renders both PDFs into place and records the release, the time and each file's digest" do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("KAMAL_VERSION").and_return("v0.5.0")

    rendered_at = freeze_time { described_class.perform_now.then { Time.current } }

    expect(CvPdf.path(:en).read).to eq("%PDF-en-1")
    expect(CvPdf.path(:pl).read).to eq("%PDF-pl-1")
    expect(metadata["release"]).to eq("v0.5.0")
    expect(CvPdf.rendered_at).to eq(rendered_at)
    expect(CvPdf.digest(:en)).to eq(Digest::SHA256.hexdigest("%PDF-en-1").first(16))
    expect(CvPdf.digest(:pl)).to eq(Digest::SHA256.hexdigest("%PDF-pl-1").first(16))
    expect(CvPdf::DIRECTORY.children.map { it.basename.to_s }).to contain_exactly("en.pdf", "pl.pdf", "render.json")
  end

  it "renders once for quick saves, and again for a save after that render started" do
    5.times { CvPdf.refresh_later }
    perform_enqueued_jobs

    expect(renders.size).to eq(1)

    CvPdf.refresh_later
    perform_enqueued_jobs

    expect(renders.size).to eq(2)
    expect(CvPdf.path(:en).read).to eq("%PDF-en-2")
  end

  it "renders for a save whose job waited while a later render failed" do
    CvPdf.refresh_later
    failing = instance_double(CvPdf::Renderer)
    allow(failing).to receive(:render).and_raise(Ferrum::TimeoutError)
    expect { CvPdf.render(renderer: failing) }.to raise_error(Ferrum::TimeoutError)

    perform_enqueued_jobs

    expect(renders.size).to eq(1)
    expect(CvPdf.state).to eq(:up_to_date)
  end

  it "renders the Base CV and every Variant" do
    variant = create(:variant)

    described_class.perform_now

    expect(CvPdf.path(:en, variant).read).to eq("%PDF-variants/#{variant.id}/en-1")
    expect(CvPdf.path(:pl, variant).read).to eq("%PDF-variants/#{variant.id}/pl-1")
  end

  it "renders for a save whose job waited while the Base CV alone was rendered on boot" do
    CvPdf.refresh_later
    render_cv_pdfs(base_only: true)

    perform_enqueued_jobs

    expect(renders.size).to eq(1)
  end

  it "runs one render at a time, keeping later ones waiting" do
    expect(described_class.concurrency_limit).to eq(1)
    expect(described_class.concurrency_on_conflict).to eq(:block)
    expect(described_class.new.concurrency_key).to eq("CvPdfJob/cv_pdf")
  end

  context "when a render fails" do
    before do
      described_class.perform_now
      allow(renderer).to receive(:render).and_raise(Ferrum::TimeoutError)
    end

    it "keeps the previous PDFs, records the failure and retries" do
      expect { described_class.perform_now }.to have_enqueued_job(described_class)
      expect(CvPdf.path(:en).read).to eq("%PDF-en-1")
      expect(CvPdf.state).to eq(:failed)
      expect(CvPdf.failed_at).to be > CvPdf.rendered_at
      expect(CvPdf::DIRECTORY.children.map { it.basename.to_s }).to contain_exactly("en.pdf", "pl.pdf", "render.json")
    end

    it "lets the error through after the 4th attempt, for Sentry" do
      CvPdf.refresh_later
      3.times { perform_enqueued_jobs(at: 1.day.from_now) }

      expect { perform_enqueued_jobs(at: 1.day.from_now) }.to raise_error(Ferrum::TimeoutError)
      expect(renderer).to have_received(:render).exactly(1 + 4).times
    end
  end
end
