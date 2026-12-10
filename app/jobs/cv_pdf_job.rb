class CvPdfJob < ApplicationJob
  limits_concurrency key: "cv_pdf", duration: CvPdf::MAX_RENDER_TIME
  retry_on StandardError, wait: :polynomially_longer, attempts: 4

  def perform
    CvPdf.render unless CvPdf.rendered_since?(enqueued_at)
  end
end
