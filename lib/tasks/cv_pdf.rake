namespace :cv do
  desc "Render the CV PDFs (EN and PL) from the CV page into generated/cv"
  task pdf: :environment do
    require Rails.root.join("lib/cv_pdf/renderer").to_s

    CvPdf::Renderer.new.render(CvPdf::DIRECTORY).each { |file| puts "Rendered #{file}" }
  end
end
