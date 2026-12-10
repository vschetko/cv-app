# The Base CV: the full CV everyone sees when no Variant applies.
#
# The Profile, the Skills, the Experiences and Education come from the
# database; the other sections still come from the YAML file config/cv.yml
# until their models exist (see docs/design.md, "Content model"). Views talk
# only to this object, so the models can replace the file without changing
# them. An Experience without Roles is left out.
#
# Translated fields are stored as `<field>_en` / `<field>_pl` pairs (ADR 0002)
# and read in the current locale; a missing or empty Polish value falls back
# to English.
class BaseCv
  CONTENT_PATH = Rails.root.join("config/cv.yml")
  SECTION_MODELS = [ ::Profile, ::Experience, ::Education, ::SkillGroup ].freeze
  SECTIONS = {
    "summary" => :summary, "skills" => :skill_groups, "experience" => :experiences,
    "education" => :education, "languages" => :languages, "projects" => :projects
  }.freeze

  Profile = Data.define(:first_name, :last_name, :headline, :location, :work_setup, :availability, :email, :links) do
    def name = "#{first_name} #{last_name}"
    def email_user = email.split("@", 2).first
    def email_domain = email.split("@", 2).last
  end
  Availability = Data.define(:state, :text) do
    def open_to_work? = state == "open_to_work"
  end
  Link = Data.define(:label, :url, :display, :icon)
  SkillGroup = Data.define(:name, :skills)
  Experience = Data.define(:company, :location, :roles, :bullets) do
    def current_role = roles.find(&:current?)
  end
  Education = Data.define(:degree, :school, :start_year, :end_year)
  Language = Data.define(:name, :level)
  # A piece of work shown on the CV; `url` and `context` (e.g. "Internal tool
  # at AirHelp") are optional.
  Project = Data.define(:name, :context, :description, :stack, :url)

  # A job title held over a period; `end_on` is nil while it is current.
  Role = Data.define(:title, :start_on, :end_on) do
    def current? = end_on.nil?
  end

  def self.load(path = CONTENT_PATH, profile: ::Profile.instance)
    new(YAML.safe_load_file(path), profile:)
  end

  def initialize(content, profile:)
    @content = content
    @record = profile
  end

  def profile
    (@profiles ||= {})[I18n.locale] ||= Profile.new(
      first_name: @record.first_name,
      last_name: @record.last_name,
      headline: @record.headline,
      location: @record.location,
      work_setup: @record.work_setup,
      availability: availability,
      email: @record.email,
      links: @record.links.map { |link| Link.new(label: link.label, url: link.url, display: link.display, icon: link.icon) }
    )
  end

  def sections
    (@sections ||= {})[I18n.locale] ||= SECTIONS.filter_map { |section, reader| section if public_send(reader).present? }
  end

  def meta_description = @record.meta_description
  def summary = @record.summary

  def created_on = Date.iso8601(@content.fetch("created"))

  def updated_on
    changes = SECTION_MODELS.filter_map { |model| model.maximum(:updated_at)&.to_date }
    [ Date.iso8601(@content.fetch("updated")), *changes ].max
  end

  # Where the Owner works now, and as what: the Experience with a Role that
  # hasn't ended; if several have one, the Role that started last wins.
  def current_experience = experiences.select(&:current_role).max_by { |experience| experience.current_role.start_on }
  def current_role = current_experience&.current_role
  def current_job = current_role && "#{current_role.title} @ #{current_experience.company}"

  def skill_groups
    (@skill_groups ||= {})[I18n.locale] ||= ::SkillGroup.ordered.includes(:skills).map do |group|
      SkillGroup.new(name: group.name, skills: group.skills.map(&:name))
    end
  end

  def experiences
    (@experiences ||= {})[I18n.locale] ||= experience_records.filter_map do |record|
      next if record.roles.empty?

      Experience.new(
        company: record.company,
        location: record.location,
        roles: record.roles.map { |role| Role.new(title: role.title, start_on: role.start_on, end_on: role.end_on) },
        bullets: record.bullets.map(&:text)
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
    ::Education.newest_first.map do |entry|
      Education.new(degree: entry.degree, school: entry.school, start_year: entry.start_year, end_year: entry.end_year)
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

  def availability
    if @record.employed? && current_job
      Availability.new(state: "employed", text: current_job)
    else
      state = @record.employed? ? "open_to_offers" : @record.availability
      Availability.new(state:, text: I18n.t("cv.availability.#{state}"))
    end
  end

  def experience_records
    @experience_records ||= ::Experience.newest_first.includes(:roles, :bullets).to_a
  end
end
