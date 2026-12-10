require "rails_helper"

RSpec.describe CvPdf do
  include ActiveSupport::Testing::TimeHelpers

  def with_release(version)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("KAMAL_VERSION").and_return(version)
    yield if block_given?
  end

  def killed_render_at(time)
    renderer = instance_double(CvPdf::Renderer)
    allow(renderer).to receive(:render).and_raise(SignalException.new("KILL"))
    travel_to(time) { expect { described_class.render(renderer:) }.to raise_error(SignalException) }
  end

  describe ".render" do
    it "keeps the PDFs a newer release rendered while this render ran, during a deploy" do
      with_release("v1")
      renderer = instance_double(CvPdf::Renderer)
      allow(renderer).to receive(:render) do |directory|
        CvPdf::PAGES.each_key { |locale| File.write(File.join(directory, "#{locale}.pdf"), "%OLD-#{locale}") }
        with_release("v2") { render_cv_pdfs("%NEW") }
        with_release("v1")
      end

      described_class.render(renderer:)

      expect(described_class.path(:en).read).to eq("%NEW-en")
      expect(described_class.digest(:en)).to eq(Digest::SHA256.hexdigest("%NEW-en").first(16))
      with_release("v2") { expect(described_class).to be_current }
      expect(described_class::DIRECTORY.glob("render-*")).to be_empty
    end

    it "removes the directories of renders abandoned over 5 minutes ago, but not of one still running" do
      abandoned = described_class::DIRECTORY.join("render-abandoned").tap(&:mkpath)
      running = described_class::DIRECTORY.join("render-running").tap(&:mkpath)
      FileUtils.touch(abandoned, mtime: 6.minutes.ago.to_time)

      render_cv_pdfs

      expect(abandoned).not_to exist
      expect(running).to exist
    end
  end

  describe ".state" do
    it "is rendering while a render runs, and failed once it has run for over 5 minutes without finishing" do
      travel_to(10.minutes.ago) { render_cv_pdfs }
      killed_render_at(4.minutes.ago)
      expect(described_class.state).to eq(:rendering)

      killed_render_at(6.minutes.ago)
      expect(described_class.state).to eq(:failed)
      expect(described_class.failed_at).to eq(6.minutes.ago.change(usec: 0))
    end

    it "is failed when a requested render hasn't started within 5 minutes" do
      travel_to(1.minute.ago) { render_cv_pdfs }
      FileUtils.touch(described_class::DIRECTORY.join("requested"))
      expect(described_class.state).to eq(:rendering)

      travel 10.minutes
      expect(described_class.state).to eq(:failed)
    end
  end

  describe ".current?" do
    it "is false when a render failed after the last one that worked" do
      with_release("v1")
      travel_to(10.minutes.ago) { render_cv_pdfs }
      expect(described_class).to be_current

      killed_render_at(6.minutes.ago)
      expect(described_class).not_to be_current
    end
  end
end
