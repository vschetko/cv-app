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

    it "removes the directories of renders abandoned over 15 minutes ago, but not of one still running" do
      abandoned = described_class::DIRECTORY.join("render-abandoned").tap(&:mkpath)
      running = described_class::DIRECTORY.join("render-running").tap(&:mkpath)
      FileUtils.touch(abandoned, mtime: 16.minutes.ago.to_time)

      render_cv_pdfs

      expect(abandoned).not_to exist
      expect(running).to exist
    end
  end

  describe "Variants" do
    let!(:acme) { create(:variant, company: "Acme Corp") }
    let!(:babbage) { create(:variant, company: "Babbage & Co") }

    def metadata = JSON.parse(described_class::DIRECTORY.join("render.json").read)

    it "renders every Variant's page in both languages into its own directory, with a digest for each file" do
      renderer = instance_double(CvPdf::Renderer)
      stub_cv_pdf_renderer(renderer)

      described_class.render(renderer:)

      expect(renderer).to have_received(:render).with(anything, {
        "en" => "/", "pl" => "/pl",
        "variants/#{acme.id}/en" => "/?for=#{acme.link_param}", "variants/#{acme.id}/pl" => "/pl?for=#{acme.link_param}",
        "variants/#{babbage.id}/en" => "/?for=#{babbage.link_param}", "variants/#{babbage.id}/pl" => "/pl?for=#{babbage.link_param}"
      })
      expect(described_class.path(:pl, acme)).to eq(described_class::DIRECTORY.join("variants/#{acme.id}/pl.pdf"))
      expect(described_class.path(:pl, acme).read).to eq("%PDF-variants/#{acme.id}/pl")
      expect(described_class.digest(:pl, acme)).to eq(Digest::SHA256.hexdigest("%PDF-variants/#{acme.id}/pl").first(16))
      expect(described_class.digest(:en)).to eq(Digest::SHA256.hexdigest("%PDF-en").first(16))
      expect(metadata["digests"].keys).to contain_exactly("en", "pl", *[ acme, babbage ].flat_map { [ "variants/#{it.id}/en", "variants/#{it.id}/pl" ] })
    end

    it "has no digest for a Variant whose PDF isn't rendered yet" do
      render_cv_pdfs(base_only: true)

      expect(described_class.digest(:en, acme)).to be_nil
      expect(described_class.path(:en, acme)).not_to exist
    end

    it "renders only the Base CV on boot, keeping the Variants' files and digests and the time the last full render started" do
      started = 10.minutes.ago.change(usec: 0)
      travel_to(started) { render_cv_pdfs("%OLD") }

      render_cv_pdfs("%NEW", base_only: true)

      expect(described_class.path(:en).read).to eq("%NEW-en")
      expect(described_class.path(:en, acme).read).to eq("%OLD-variants/#{acme.id}/en")
      expect(described_class.digest(:en)).to eq(Digest::SHA256.hexdigest("%NEW-en").first(16))
      expect(described_class.digest(:en, acme)).to eq(Digest::SHA256.hexdigest("%OLD-variants/#{acme.id}/en").first(16))
      expect(metadata["rendered_from"]).to eq(started.iso8601(6))
      expect(described_class.rendered_at).to be > started
    end

    it "still moves the Base CV's files and every Variant's that rendered into place when a Variant's page fails" do
      travel_to(10.minutes.ago) { render_cv_pdfs("%OLD") }
      error = RuntimeError.new("variants/#{acme.id}/en answered 500")
      renderer = instance_double(CvPdf::Renderer)
      allow(renderer).to receive(:render) do |directory, pages|
        pages.except("variants/#{acme.id}/en").each_key do |key|
          FileUtils.mkdir_p(File.dirname(File.join(directory, key)))
          File.write(File.join(directory, "#{key}.pdf"), "%NEW-#{key}")
        end
        raise error
      end

      expect { described_class.render(renderer:) }.to raise_error(error)

      expect(described_class.path(:en).read).to eq("%NEW-en")
      expect(described_class.digest(:en)).to eq(Digest::SHA256.hexdigest("%NEW-en").first(16))
      expect(described_class.path(:pl, babbage).read).to eq("%NEW-variants/#{babbage.id}/pl")
      expect(described_class.path(:pl, acme).read).to eq("%NEW-variants/#{acme.id}/pl")
      expect(described_class.path(:en, acme).read).to eq("%OLD-variants/#{acme.id}/en")
      expect(described_class.digest(:en, acme)).to eq(Digest::SHA256.hexdigest("%OLD-variants/#{acme.id}/en").first(16))
      expect(described_class.state).to eq(:failed)
      expect(described_class.rendered_since?(5.minutes.ago)).to be(false)
      expect(described_class::DIRECTORY.glob("render-*")).to be_empty
    end

    it "removes the files and digests of Variants deleted without callbacks in a full render" do
      render_cv_pdfs
      babbage.delete
      render_cv_pdfs(base_only: true)
      expect(described_class::DIRECTORY.join("variants/#{babbage.id}")).to exist

      render_cv_pdfs

      expect(described_class::DIRECTORY.join("variants").children.map { it.basename.to_s }).to eq([ acme.id.to_s ])
      expect(metadata["digests"].keys).to contain_exactly("en", "pl", "variants/#{acme.id}/en", "variants/#{acme.id}/pl")
    end
  end

  describe ".state" do
    it "is rendering while a render runs, and failed once it has run for over 15 minutes without finishing" do
      travel_to(30.minutes.ago) { render_cv_pdfs }
      killed_render_at(14.minutes.ago)
      expect(described_class.state).to eq(:rendering)

      killed_render_at(16.minutes.ago)
      expect(described_class.state).to eq(:failed)
      expect(described_class.failed_at).to eq(16.minutes.ago.change(usec: 0))
    end

    it "is failed when a requested render hasn't started within 15 minutes" do
      travel_to(1.minute.ago) { render_cv_pdfs }
      FileUtils.touch(described_class::DIRECTORY.join("requested"))
      expect(described_class.state).to eq(:rendering)

      travel 14.minutes
      expect(described_class.state).to eq(:rendering)

      travel 2.minutes
      expect(described_class.state).to eq(:failed)
    end
  end

  describe ".current?" do
    it "is false when a render failed after the last one that worked" do
      with_release("v1")
      travel_to(30.minutes.ago) { render_cv_pdfs }
      expect(described_class).to be_current

      killed_render_at(16.minutes.ago)
      expect(described_class).not_to be_current
    end
  end
end
