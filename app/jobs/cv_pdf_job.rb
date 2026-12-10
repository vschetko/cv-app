class CvPdfJob < ApplicationJob
  limits_concurrency key: "cv_pdf", duration: 5.minutes
  retry_on StandardError, wait: :polynomially_longer, attempts: 4

  def perform
    CvPdf.render unless CvPdf.started_since?(enqueued_at)
  end
end
