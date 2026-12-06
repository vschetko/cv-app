# The Base CV: the full CV everyone sees when no Variant applies.
#
# Until the content models and the admin area exist, its content is the YAML
# file config/cv.yml (see docs/design.md, "Content model"). Views talk only to
# this object, so the models can replace the file without changing them.
#
# Translated fields are stored as `<field>_en` / `<field>_pl` pairs (ADR 0002)
# and read in the current locale; a missing or empty Polish value falls back
# to English.
class BaseCv
  CONTENT_PATH = Rails.root.join("config/cv.yml")

  Profile = Data.define(:name, :headline, :location, :work_setup, :availability, :email, :links)
  Link = Data.define(:label, :url, :display, :icon)
  SkillGroup = Data.define(:name, :items)
  Experience = Data.define(:company, :location, :roles, :bullets)
  Education = Data.define(:degree, :school, :start_year, :end_year)
  Language = Data.define(:name, :level)
  # A piece of work shown on the CV; `url` and `context` (e.g. "Internal tool
  # at AirHelp") are optional.
  Project = Data.define(:name, :context, :description, :stack, :url)

  # A job title held over a period; `end_on` is nil while it is current.
  Role = Data.define(:title, :start_on, :end_on) do
    def current? = end_on.nil?
  end

  def self.load(path = CONTENT_PATH)
    new(YAML.safe_load_file(path))
  end

  def initialize(content)
    @content = content
  end

  def profile
    data = @content.fetch("profile")
    Profile.new(
      name: data.fetch("name"),
      headline: translated(data, "headline"),
      location: translated(data, "location"),
      work_setup: translated(data, "work_setup"),
      availability: translated(data, "availability"),
      email: data.fetch("email"),
      links: data.fetch("links", []).map { |link| build_link(link) }
    )
  end

  def meta_description = translated(@content, "meta_description")

  # First published and last changed, as dates ("YYYY-MM-DD" in the file).
  def created_on = Date.iso8601(@content.fetch("created"))
  def updated_on = Date.iso8601(@content.fetch("updated"))

  def summary = translated(@content, "summary")

  # Where the owner works now, and as what: the experience whose latest role
  # hasn't ended.
  def current_experience = experiences.find { |experience| experience.roles.first.current? }
  def current_role = current_experience&.roles&.first

  def skill_groups
    @content.fetch("skills", []).map do |group|
      SkillGroup.new(name: translated(group, "group"), items: translated(group, "items"))
    end
  end

  def experiences
    @content.fetch("experiences", []).map do |experience|
      Experience.new(
        company: experience.fetch("company"),
        location: translated(experience, "location"),
        roles: experience.fetch("roles").map { |role| build_role(role) },
        bullets: translated(experience, "bullets") || []
      )
    end
  end

  def projects
    @content.fetch("projects", []).map do |project|
      Project.new(
        name: translated(project, "name"),
        context: translated(project, "context"),
        description: translated(project, "description"),
        stack: project.fetch("stack"),
        url: project["url"]
      )
    end
  end

  def education
    @content.fetch("education", []).map do |entry|
      Education.new(
        degree: translated(entry, "degree"),
        school: translated(entry, "school"),
        start_year: entry["start"],
        end_year: entry["end"]
      )
    end
  end

  def languages
    @content.fetch("languages", []).map do |language|
      Language.new(name: translated(language, "name"), level: translated(language, "level"))
    end
  end

  # Consent line for the recruitment process; only the Polish CV PDF has one.
  def recruitment_consent = translated(@content, "recruitment_consent", fallback: false)

  private

  def translated(data, field, fallback: true)
    value = data["#{field}_#{I18n.locale}"]
    return value if value.present? || !fallback

    data["#{field}_en"]
  end

  def build_link(link)
    Link.new(label: link.fetch("label"), url: link.fetch("url"), display: link.fetch("display"), icon: link["icon"])
  end

  def build_role(role)
    Role.new(title: role.fetch("title"), start_on: month(role.fetch("start")), end_on: role["end"] && month(role["end"]))
  end

  def month(value)
    Date.strptime(value.to_s, "%Y-%m")
  end
end
