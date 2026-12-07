class CvPdf
  DIRECTORY = Rails.root.join("generated/cv")
  PAGES = { "en" => "/", "pl" => "/pl" }.freeze

  def self.path(locale)
    name = PAGES.keys.find { it == locale.to_s } || raise(ArgumentError, "no CV PDF for #{locale}")
    DIRECTORY.join("#{name}.pdf")
  end

  def self.filename(name, locale)
    suffix = locale.to_s == I18n.default_locale.to_s ? "" : "-#{locale.to_s.upcase}"
    "#{name.parameterize(preserve_case: true)}-CV#{suffix}.pdf"
  end
end
