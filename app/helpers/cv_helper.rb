module CvHelper
  # "Jun 2025 – Present", with machine-readable <time> elements.
  def cv_period(role)
    to = role.current? ? t("cv.present") : cv_month(role.end_on)
    safe_join([ cv_month(role.start_on), to ], " – ")
  end

  def cv_month(date)
    tag.time(l(date, format: :month_year), datetime: date.strftime("%Y-%m"))
  end

  # JSON-LD for search engines: the page is a ProfilePage about one Person
  # (https://developers.google.com/search/docs/appearance/structured-data/profile-page).
  def cv_structured_data(cv)
    profile = cv.profile
    data = {
      "@context": "https://schema.org",
      "@type": "ProfilePage",
      url: root_url,
      inLanguage: I18n.locale.to_s,
      mainEntity: {
        "@type": "Person",
        name: profile.name,
        description: profile.headline,
        image: image_url("profile.jpg"),
        sameAs: profile.links.map(&:url)
      }
    }
    tag.script(json_escape(data.to_json).html_safe, type: "application/ld+json") # rubocop:disable Rails/OutputSafety
  end
end
