module CvHelper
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

  # A section title, with the path "../" before it.
  def cv_section_heading(section)
    tag.h2(id: section) { cv_path("../") + t("cv.sections.#{section}") }
  end

  # The path before an item of a section, e.g. "../skl/" before a skill group.
  def cv_item_path(section)
    cv_path("../#{CV_SECTION_PATHS.fetch(section)}/")
  end

  # A path such as "../skl/", shown while its block is highlighted or hovered
  # and typed out one character at a time (see cv.css). Each character is
  # drawn from its data attribute, so it stays out of the page's text (copy
  # and paste, search, parsers); the path is hidden from screen readers too.
  def cv_path(path)
    chars = safe_join(path.chars.map { |char| tag.span(class: "cv-char", data: { char: char }) })
    tag.span(chars, class: "cv-path", aria: { hidden: true })
  end

  # Splits a skills line such as "AWS (EC2, S3), Docker · GitHub Actions" into
  # items at top-level commas and middle dots, keeping parentheses together.
  def cv_skill_items(line)
    items = []
    current = +""
    depth = 0
    line.each_char do |char|
      depth += 1 if char == "("
      depth -= 1 if char == ")"
      if depth.zero? && (char == "," || char == "·")
        items << current.strip
        current = +""
      else
        current << char
      end
    end
    (items << current.strip).reject(&:empty?)
  end

  # JSON-LD for search engines: the page is a ProfilePage about one Person
  # (https://developers.google.com/search/docs/appearance/structured-data/profile-page),
  # described with schema.org's Person properties: current job and employer,
  # home city, school, skills and languages. The email stays out, as in the HTML.
  def cv_structured_data(cv)
    profile = cv.profile
    current = cv.experiences.find { |experience| experience.roles.first.current? }
    person = {
      "@type": "Person",
      name: profile.name,
      description: profile.headline,
      image: image_url("profile.jpg"),
      jobTitle: current&.roles&.first&.title,
      worksFor: current && { "@type": "Organization", name: current.company },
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
