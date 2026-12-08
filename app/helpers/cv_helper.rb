module CvHelper
  OG_LOCALES = { en: "en_US", pl: "pl_PL" }.freeze

  # The CV's address in a language: English at "/", the others under their
  # code ("/pl"). cv_link_path gives the same as a path, for links within
  # the site.
  def cv_url(locale) = root_url(locale: cv_locale_segment(locale))
  def cv_link_path(locale) = root_path(locale: cv_locale_segment(locale))

  # The CV's address in each language, keyed by language code.
  def cv_urls
    I18n.available_locales.to_h { |locale| [ locale.to_s, cv_url(locale) ] }
  end

  # The URL's language segment: none for the default language.
  def cv_locale_segment(locale)
    locale unless locale.to_sym == I18n.default_locale
  end

  # Open Graph's name for a language ("pl_PL").
  def cv_og_locale(locale)
    OG_LOCALES.fetch(locale.to_sym)
  end

  # "Jun 2025 – Present", with machine-readable <time> elements.
  def cv_period(role)
    to = role.current? ? t("cv.present") : cv_month(role.end_on)
    safe_join([ cv_month(role.start_on), to ], " – ")
  end

  def cv_month(date)
    tag.time(l(date, format: :month_year), datetime: date.strftime("%Y-%m"))
  end

  # Folder-like names for the sections, used in the path before a skill
  # group or a job ("../skl/").
  CV_SECTION_PATHS = {
    "skills" => "skl", "experience" => "exp", "projects" => "prj", "education" => "edu", "languages" => "lang"
  }.freeze

  # A section title, with the path "../" before it. The title text has its
  # own span, which slides aside when the path opens (see cv.css).
  def cv_section_heading(section)
    tag.h2(id: section) { cv_path_hint("../") + tag.span(t("cv.sections.#{section}"), class: "cv-heading-text") }
  end

  # The path before an item of a section, e.g. "../skl/" before a skill group.
  def cv_item_path_hint(section)
    cv_path_hint("../#{CV_SECTION_PATHS.fetch(section)}/")
  end

  # A path such as "../skl/", shown while its block is highlighted or hovered
  # and typed out one character at a time (see cv.css). Each character is
  # drawn from its data attribute, so it stays out of the page's text (copy
  # and paste, search, parsers); the path is hidden from screen readers too.
  def cv_path_hint(path)
    last = path.length - 1
    chars = safe_join(path.chars.each_with_index.map do |char, i|
      tag.span(class: "cv-char", data: { char: char }, style: "--i: #{i}; --r: #{last - i}")
    end)
    tag.span(chars, class: "cv-path", aria: { hidden: true })
  end

  # One skill (or language) in a list of chips: plain text in the HTML; the
  # chips controller makes it a toggle button in the browser. Enter and
  # Space press it, as they do a native button (Space would also scroll the
  # page); the arrow keys, Home and End move between the chips of its list.
  CV_CHIP_ACTIONS = %w[
    click->chips#toggle
    keydown.enter->chips#toggle:prevent keydown.space->chips#toggle:prevent
    keydown.right->chips#next:prevent keydown.down->chips#next:prevent
    keydown.left->chips#previous:prevent keydown.up->chips#previous:prevent
    keydown.home->chips#first:prevent keydown.end->chips#last:prevent
  ].join(" ").freeze

  def cv_chip(content)
    tag.li(tag.span(content, class: "cv-chip", data: { chips_target: "chip", action: CV_CHIP_ACTIONS }))
  end

  # Splits a skills line such as "AWS (EC2, S3), Docker · GitHub Actions" into
  # items at top-level commas and middle dots, keeping parentheses together.
  # (Parentheses don't nest in the content.)
  def cv_skill_items(line)
    line.split(/[,·](?![^()]*\))/).map(&:strip).reject(&:empty?)
  end

  # A muted aside after a title, such as a job's location: "· Remote".
  def cv_aside(text)
    tag.span(class: "cv-muted") { tag.span("· ", class: "cv-separator") + text }
  end

  # JSON-LD for search engines: the page is a ProfilePage about one Person
  # (https://developers.google.com/search/docs/appearance/structured-data/profile-page),
  # described with schema.org's Person properties: current job and employer,
  # home city, school, skills and languages. The email stays out, as in the HTML.
  def cv_structured_data(cv)
    profile = cv.profile
    person = {
      "@type": "Person",
      name: profile.name,
      description: profile.headline,
      image: image_url("profile.jpg"),
      jobTitle: cv.current_role&.title,
      worksFor: cv.current_experience && { "@type": "Organization", name: cv.current_experience.company },
      homeLocation: { "@type": "Place", name: profile.location },
      alumniOf: cv.education.map { |entry| { "@type": "CollegeOrUniversity", name: entry.school } }.presence,
      knowsAbout: cv.skill_groups.flat_map { |group| cv_skill_items(group.items) }.presence,
      knowsLanguage: cv.languages.map(&:name).presence,
      sameAs: profile.links.map(&:url)
    }.compact
    data = {
      "@context": "https://schema.org",
      "@type": "ProfilePage",
      url: root_url,
      inLanguage: I18n.locale.to_s,
      dateCreated: cv.created_on.iso8601,
      dateModified: cv.updated_on.iso8601,
      mainEntity: person
    }
    tag.script(json_escape(data.to_json).html_safe, type: "application/ld+json") # rubocop:disable Rails/OutputSafety
  end
end
