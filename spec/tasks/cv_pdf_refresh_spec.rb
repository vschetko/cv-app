require "rails_helper"
require "rake"

RSpec.describe "cv:pdf:refresh" do
  before(:context) { Rails.application.load_tasks if Rake::Task.tasks.none? { _1.name == "cv:pdf:refresh" } }

  subject(:task) { Rake::Task["cv:pdf:refresh"] }

  let(:renderer) { instance_double(CvPdf::Renderer) }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("KAMAL_VERSION").and_return("v0.5.0")
    allow(CvPdf::Renderer).to receive(:new).with(timeout: 10).and_return(renderer)
    allow(renderer).to receive(:render) do |directory|
      CvPdf::PAGES.each_key { |locale| File.write(File.join(directory, "#{locale}.pdf"), "%PDF-#{locale}") }
    end
  end

  after { task.reenable }

  it "renders the PDFs when this release has none" do
    expect { task.invoke }.to output(/Rendered the CV PDFs/).to_stdout

    expect(renderer).to have_received(:render).once
    expect(CvPdf.current?).to be(true)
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
