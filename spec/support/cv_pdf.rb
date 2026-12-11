module CvPdfHelpers
  def stub_cv_pdf_renderer(renderer, content = "%PDF")
    allow(renderer).to receive(:render) do |directory, pages|
      pages.each_key do |key|
        FileUtils.mkdir_p(File.dirname(File.join(directory, key)))
        File.write(File.join(directory, "#{key}.pdf"), "#{content}-#{key}")
      end
    end
  end

  def render_cv_pdfs(content = "%PDF", base_only: false)
    renderer = instance_double(CvPdf::Renderer)
    stub_cv_pdf_renderer(renderer, content)
    CvPdf.render(renderer:, base_only:)
  end
end

RSpec.configure do |config|
  config.include CvPdfHelpers

  config.before do
    @cv_pdf_directory = Pathname(Dir.mktmpdir)
    stub_const("CvPdf::DIRECTORY", @cv_pdf_directory)
  end

  config.after { FileUtils.remove_entry(@cv_pdf_directory) }
end
