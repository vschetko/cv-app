module CvPdfHelpers
  def render_cv_pdfs(content = "%PDF")
    renderer = instance_double(CvPdf::Renderer)
    allow(renderer).to receive(:render) do |directory|
      CvPdf::PAGES.each_key { |locale| File.write(File.join(directory, "#{locale}.pdf"), "#{content}-#{locale}") }
    end
    CvPdf.render(renderer:)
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
