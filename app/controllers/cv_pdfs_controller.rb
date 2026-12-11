class CvPdfsController < ApplicationController
  include VariantLink

  allow_unauthenticated_access

  def show
    path = CvPdf.path(I18n.locale, @variant)
    return head :not_found unless path.file?

    response.headers["X-Robots-Tag"] = "noindex"
    expires_in 5.minutes, public: true unless @variant
    send_file path, type: "application/pdf", disposition: "attachment",
      filename: CvPdf.filename(BaseCv.load.profile.name, I18n.locale)
  end
end
