# The Base CV: the full CV everyone sees when no Variant applies.
#
# Every section comes from the database (see docs/design.md, "Content
# model"); db/seeds/cv.yml only fills an empty database, through
# BaseCv::Import. Views talk only to this object. An Experience without Roles
# is left out.
#
# Translated fields are stored as `<field>_en` / `<field>_pl` pairs (ADR 0002)
# and read in the current locale; a missing or empty Polish value falls back
# to English.
class BaseCv
  CREATED_ON = Date.new(2026, 12, 5)
  SECTION_MODELS = [ ::Profile, ::Experience, ::Education, ::SkillGroup, ::Language, ::Project ].freeze
  SECTIONS = {
    "summary" => :summary, "skills" => :skill_groups, "experience" => :experiences,
    "education" => :education, "languages" => :languages, "projects" => :projects
  }.freeze

  Profile = Data.define(:first_name, :last_name, :headline, :location, :work_setup, :availability, :email, :phone, :links) do
    def name = "#{first_name} #{last_name}"
    def email_user = email.split("@", 2).first
    def email_domain = email.split("@", 2).last
    def phone_uri = "tel:#{phone.delete("^0-9+")}"
  end
  Availability = Data.define(:state, :text) do
    def open_to_work? = state == "open_to_work"
  end
  Link = Data.define(:label, :url, :display, :icon)

  module Highlightable
    def initialize(highlighted: false, **) = super
  end

  SkillGroup = Data.define(:name, :skills)
  Skill = Data.define(:id, :name, :highlighted) { include Highlightable }
  Experience = Data.define(:id, :company, :location, :roles, :bullets, :highlighted) do
    include Highlightable

    def current_role = roles.find(&:current?)
  end
  Education = Data.define(:degree, :school, :start_year, :end_year)
  Language = Data.define(:name, :level)
  # A piece of work shown on the CV; `url` and `context` (e.g. "Internal tool
  # at AirHelp") are optional.
  Project = Data.define(:id, :name, :context, :description, :stack, :url, :highlighted) { include Highlightable }

  # A job title held over a period; `end_on` is nil while it is current.
  Role = Data.define(:title, :start_on, :end_on) do
    def current? = end_on.nil?
  end

  def self.load(profile: ::Profile.instance) = new(profile:)

  def self.content_changed_at = SECTION_MODELS.filter_map { |model| model.maximum(:updated_at) }.max

  def initialize(profile:)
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
      phone: nil,
      links: @record.links.map { |link| Link.new(label: link.label, url: link.url, display: link.display, icon: link.icon) }
    )
  end

  def sections
    (@sections ||= {})[I18n.locale] ||= SECTIONS.filter_map { |section, reader| section if public_send(reader).present? }
  end

  def meta_description = @record.meta_description
  def summary = @record.summary
  def recruitment_consent = I18n.t("cv.recruitment_consent", default: "").presence

  def created_on = CREATED_ON

  def updated_on
    @updated_on ||= (Revision.maximum(:created_at) || self.class.content_changed_at)&.to_date || CREATED_ON
  end

  # Where the Owner works now, and as what: the Experience with a Role that
  # hasn't ended; if several have one, the Role that started last wins.
  def current_experience = experiences.select(&:current_role).max_by { |experience| experience.current_role.start_on }
  def current_role = current_experience&.current_role
  def current_job = current_role && "#{current_role.title} @ #{current_experience.company}"

  def skill_groups
    (@skill_groups ||= {})[I18n.locale] ||= ::SkillGroup.ordered.includes(:skills).map do |group|
      SkillGroup.new(name: group.name, skills: group.skills.map { |skill| Skill.new(id: skill.id, name: skill.name) })
    end
  end

  def experiences
    (@experiences ||= {})[I18n.locale] ||= experience_records.filter_map do |record|
      next if record.roles.empty?

      Experience.new(
        id: record.id,
        company: record.company,
        location: record.location,
        roles: record.roles.map { |role| Role.new(title: role.title, start_on: role.start_on, end_on: role.end_on) },
        bullets: record.bullets.map(&:text)
      )
    end
  end

  def projects
    (@projects ||= {})[I18n.locale] ||= ::Project.ordered.includes(:stack_items).map do |project|
      Project.new(id: project.id, name: project.name, context: project.context, description: project.description,
        stack: project.stack_items.map(&:name), url: project.url)
    end
  end

  def education
    (@education ||= {})[I18n.locale] ||= ::Education.newest_first.map do |entry|
      Education.new(degree: entry.degree, school: entry.school, start_year: entry.start_year, end_year: entry.end_year)
    end
  end

  def languages
    (@languages ||= {})[I18n.locale] ||= ::Language.ordered.map { |language| Language.new(name: language.name, level: language.level_name) }
  end

  private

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
