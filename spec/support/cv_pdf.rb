RSpec.configure do |config|
  config.before do
    @cv_pdf_directory = Pathname(Dir.mktmpdir)
    stub_const("CvPdf::DIRECTORY", @cv_pdf_directory)
  end

  config.after { FileUtils.remove_entry(@cv_pdf_directory) }
end
