module AdminHelper
  LANGUAGES = { "en" => "English", "pl" => "Polish" }.freeze

  def cv_pdf_status
    case CvPdf.state
    when :rendering then "Rendering…"
    when :up_to_date then "Up to date (rendered #{admin_time(CvPdf.rendered_at)})"
    when :failed
      previous = CvPdf.rendered_at ? "the version from #{admin_time(CvPdf.rendered_at)}" : "no PDF yet"
      "Failed at #{admin_time(CvPdf.failed_at)}. Visitors get #{previous}."
    else "Not rendered yet"
    end
  end

  def admin_variant_link(variant) = root_url(locale: cv_locale_segment(variant.default_locale), for: variant.link_param)

  def admin_time(time) = time.strftime(time.today? ? "%H:%M" : "%-d %b %H:%M")
end
