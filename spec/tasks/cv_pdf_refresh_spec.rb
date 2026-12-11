require "rails_helper"
require "rake"

RSpec::Matchers.define_negated_matcher :not_have_enqueued_job, :have_enqueued_job

RSpec.describe "cv:pdf:refresh" do
  include ActiveJob::TestHelper

  before(:context) { Rails.application.load_tasks if Rake::Task.tasks.none? { _1.name == "cv:pdf:refresh" } }

  subject(:task) { Rake::Task["cv:pdf:refresh"] }

  let(:renderer) { instance_double(CvPdf::Renderer) }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("KAMAL_VERSION").and_return("v0.5.0")
    allow(CvPdf::Renderer).to receive(:new).with(timeout: 10).and_return(renderer)
    stub_cv_pdf_renderer(renderer)
  end

  after { task.reenable }

  it "renders the PDFs when this release has none" do
    expect { task.invoke }.to output(/Rendered the CV PDFs/).to_stdout

    expect(renderer).to have_received(:render).once
    expect(CvPdf.current?).to be(true)
  end

  it "renders the Base CV alone, without a delayed render when there are no Variants" do
    expect { task.invoke }.to output.to_stdout.and not_have_enqueued_job(CvPdfJob)

    expect(renderer).to have_received(:render).with(anything, CvPdf::PAGES)
  end

  it "renders the Base CV alone and queues every Variant's render for 2 minutes later, past the deploy" do
    variant = create(:variant)
    clear_enqueued_jobs
    queued_while_rendering = nil
    allow(renderer).to receive(:render) do |directory, pages|
      queued_while_rendering = enqueued_jobs.size
      pages.each_key { |key| File.write(File.join(directory, "#{key}.pdf"), "%PDF-#{key}") }
    end

    expect { task.invoke }.to output(/Rendered the CV PDFs/).to_stdout
      .and have_enqueued_job(CvPdfJob).at(a_value_within(5.seconds).of(2.minutes.from_now))

    expect(renderer).to have_received(:render).with(anything, CvPdf::PAGES)
    expect(CvPdf.digest(:en, variant)).to be_nil
    expect(CvPdf.current?).to be(true)
    expect(queued_while_rendering).to eq(0)
  end

  it "queues every Variant's render even when the Base CV's render fails" do
    create(:variant)
    allow(renderer).to receive(:render).and_raise(Ferrum::TimeoutError)
    allow(Sentry).to receive(:capture_exception)

    expect { task.invoke }.to output.to_stderr.and have_enqueued_job(CvPdfJob)
  end

  it "doesn't render again after a restart of the same release" do
    CvPdf.render(renderer:)

    expect { task.invoke }.to output(/current/).to_stdout
    expect(renderer).to have_received(:render).once
  end

  it "renders again for another release" do
    allow(ENV).to receive(:[]).with("KAMAL_VERSION").and_return("v0.4.0")
    CvPdf.render(renderer:)
    allow(ENV).to receive(:[]).with("KAMAL_VERSION").and_return("v0.5.0")

    expect { task.invoke }.to output(/Rendered the CV PDFs/).to_stdout
    expect(renderer).to have_received(:render).twice
  end

  it "renders again after a restart when a render failed since the last one that worked" do
    CvPdf.render(renderer:)
    failing = instance_double(CvPdf::Renderer)
    allow(failing).to receive(:render).and_raise(Ferrum::TimeoutError)
    expect { CvPdf.render(renderer: failing) }.to raise_error(Ferrum::TimeoutError)

    expect { task.invoke }.to output(/Rendered the CV PDFs/).to_stdout
    expect(renderer).to have_received(:render).twice
  end

  it "reports a failure to Sentry and lets the app boot" do
    error = Ferrum::TimeoutError.new
    allow(renderer).to receive(:render).and_raise(error)
    allow(Sentry).to receive(:capture_exception)

    expect { task.invoke }.to output(/weren't rendered: Ferrum::TimeoutError/).to_stderr
    expect(Sentry).to have_received(:capture_exception).with(error)
    expect(CvPdf.state).to eq(:failed)
  end
end
