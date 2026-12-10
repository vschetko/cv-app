class BaseCv::Import
  SEED_PATH = Rails.root.join("db/seeds/cv.yml")
  PROFILE_FIELDS = %w[first_name last_name email availability] +
    %w[headline location work_setup summary meta_description].flat_map { |field| [ "#{field}_en", "#{field}_pl" ] }
  LINK_FIELDS = %w[label url display icon].freeze
  EDUCATION_FIELDS = %w[degree_en degree_pl school_en school_pl].freeze
  LIST_SEPARATOR = /[,·](?![^()]*\))/
  LANGUAGE_FIELDS = %w[name_en name_pl level].freeze
  PROJECT_FIELDS = %w[name_en name_pl context_en context_pl description_en description_pl url].freeze

  Error = Class.new(StandardError)

  def self.call(path = SEED_PATH) = new(YAML.safe_load_file(path)).call

  def initialize(content)
    @content = content
    @changed_at = Time.zone.parse(content.fetch("updated"))
  end

  def call
    imported = []
    ApplicationRecord.transaction do
      imported << "Experience" if import_section("Experience", Experience) { import_experiences }
      imported << "Profile" if import_section("Profile", Profile) { import_profile }
      imported << "Education" if import_section("Education", Education) { import_education }
      imported << "Skills" if import_section("Skills", SkillGroup) { import_skills }
      imported << "Languages" if import_section("Languages", Language) { import_languages }
      imported << "Projects" if import_section("Projects", Project) { import_projects }
      Revision.record_current(created_at: BaseCv.content_changed_at) if Revision.none? && Profile.exists?
    end
    imported
  end

  private

  def import_section(section, model)
    return false if BaseCv::ImportedSection.exists?(section:)

    BaseCv::ImportedSection.create!(section:)
    return false if model.exists?

    yield
    true
  end

  def import_profile
    data = @content.fetch("profile")
    Profile.no_touching do
      Profile.create!(**data.slice(*PROFILE_FIELDS).symbolize_keys, **timestamps,
        links_attributes: data.fetch("links", []).each_with_index.map do |link, position|
          { **link.slice(*LINK_FIELDS).symbolize_keys, position:, **timestamps }
        end)
    end
  end

  def import_experiences
    Experience.no_touching do
      @content.fetch("experiences", []).each do |data|
        Experience.create!(**data.slice("company", "location_en", "location_pl").symbolize_keys, **timestamps,
          roles_attributes: data.fetch("roles").map do |role|
            { title: role.fetch("title"), start_on: role.fetch("start").to_s, end_on: role["end"]&.to_s, **timestamps }
          end,
          bullets_attributes: bullet_pairs(data).each_with_index.map do |(text_en, text_pl), position|
            { text_en:, text_pl:, position:, **timestamps }
          end)
      end
    end
  end

  def bullet_pairs(data)
    english = data.fetch("bullets_en", [])
    polish = data.fetch("bullets_pl", [])
    if polish.any? && polish.size != english.size
      raise Error, "Experience at #{data.fetch("company")} has #{english.size} English and #{polish.size} Polish bullets; " \
        "they are paired by position, so the counts must match"
    end

    english.zip(polish)
  end

  def import_education
    @content.fetch("education", []).each do |entry|
      Education.create!(**entry.slice(*EDUCATION_FIELDS).symbolize_keys,
        start_year: entry.fetch("start"), end_year: entry.fetch("end"), **timestamps)
    end
  end

  def import_skills
    groups = @content.fetch("skills", []).map { |group| [ group, skill_pairs(group) ] }
    SkillGroup.no_touching do
      groups.each_with_index do |(group, pairs), position|
        SkillGroup.create!(name_en: group.fetch("group_en"), name_pl: polish(group["group_en"], group["group_pl"]),
          position:, **timestamps,
          skills_attributes: pairs.each_with_index.map do |(name_en, name_pl), skill_position|
            { name_en:, name_pl: polish(name_en, name_pl), position: skill_position, **timestamps }
          end)
      end
    end
  end

  def skill_pairs(group)
    english = list_names(group.fetch("items_en"))
    polish = list_names(group["items_pl"])
    if polish.any? && polish.size != english.size
      raise Error, "Skill group #{group.fetch("group_en")} has #{english.size} English and #{polish.size} Polish Skills; " \
        "they are paired by position, so the counts must match"
    end

    english.zip(polish)
  end

  def list_names(text) = text.to_s.split(LIST_SEPARATOR).map(&:strip).reject(&:empty?)

  def polish(english, polish) = (polish unless polish == english)

  def import_languages
    @content.fetch("languages", []).each_with_index do |entry, position|
      unless Language::LEVELS.include?(entry["level"])
        raise Error, "Language #{entry.fetch("name_en")} has the level #{entry["level"].inspect}; " \
          "it must be one of #{Language::LEVELS.join(", ")}"
      end

      Language.create!(**entry.slice(*LANGUAGE_FIELDS).symbolize_keys, position:, **timestamps)
    end
  end

  def import_projects
    Project.no_touching do
      @content.fetch("projects", []).each_with_index do |entry, position|
        Project.create!(**entry.slice(*PROJECT_FIELDS).symbolize_keys, position:, **timestamps,
          stack_items_attributes: list_names(entry["stack"]).each_with_index.map do |name, item_position|
            { name:, position: item_position, **timestamps }
          end)
      end
    end
  end

  def timestamps = { created_at: @changed_at, updated_at: @changed_at }
end
