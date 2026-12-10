namespace :cv do
  desc "Render the CV PDFs (EN and PL) from the CV page into storage/cv"
  task pdf: :environment do
    CvPdf.render
    CvPdf::PAGES.each_key { |locale| puts "Rendered #{CvPdf.path(locale)}" }
  end

  namespace :pdf do
    desc "Render the CV PDFs unless this release has rendered them already (run on boot)"
    task refresh: :environment do
      if CvPdf.current?
        puts "The CV PDFs are current"
      else
        CvPdf.render(renderer: CvPdf::Renderer.new(timeout: 10))
        puts "Rendered the CV PDFs"
      end
    rescue StandardError => error
      Sentry.capture_exception(error)
      warn "The CV PDFs weren't rendered: #{error.class}: #{error.message}"
    end
  end
end
