namespace :cv do
  desc "Render the CV PDFs (EN and PL) of the Base CV and every Variant from the CV page into storage/cv"
  task pdf: :environment do
    CvPdf.render
    CvPdf::PAGES.each_key { |locale| puts "Rendered #{CvPdf.path(locale)}" }
  end

  namespace :pdf do
    desc "Render the Base CV's PDFs unless this release has rendered them already, and queue the Variants' (run on boot)"
    task refresh: :environment do
      if CvPdf.current?
        puts "The CV PDFs are current"
      else
        begin
          CvPdf.render(renderer: CvPdf::Renderer.new(timeout: 10), base_only: true)
          puts "Rendered the CV PDFs"
        ensure
          CvPdfJob.set(wait: 2.minutes).perform_later if Variant.exists?
        end
      end
    rescue StandardError => error
      Sentry.capture_exception(error)
      warn "The CV PDFs weren't rendered: #{error.class}: #{error.message}"
    end
  end
end
