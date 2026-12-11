class VariantCv
  SECTIONS = BaseCv::SECTIONS.to_a.insert(BaseCv::SECTIONS.keys.index("summary") + 1, [ "why", :why ]).to_h.freeze

  delegate :meta_description, :created_on, :current_experience, :current_role, :education, :languages, to: :@base_cv
  delegate :company, to: :@variant

  def initialize(base_cv, variant)
    @base_cv = base_cv
    @variant = variant
  end

  def profile
    base = @base_cv.profile
    base.with(email: @variant.email || base.email, phone: @variant.phone)
  end

  def sections
    (@sections ||= {})[I18n.locale] ||= SECTIONS.filter_map { |section, reader| section if public_send(reader).present? }
  end

  def summary = @variant.summary.presence || @base_cv.summary
  def why = @variant.why.presence

  def recruitment_consent
    key = @variant.job_title ? "with_job_title" : "without_job_title"
    I18n.t("cv.variant_recruitment_consent.#{key}", company: @variant.company, job_title: @variant.job_title, default: "").presence
  end

  def updated_on = [ @base_cv.updated_on, @variant.updated_at.to_date ].max

  def skill_groups
    (@skill_groups ||= {})[I18n.locale] ||= @base_cv.skill_groups.filter_map do |group|
      skills = tailor("Skill", group.skills, highlights_first: true)
      group.with(skills:) if skills.any?
    end
  end

  def experiences = (@experiences ||= {})[I18n.locale] ||= tailor("Experience", @base_cv.experiences)
  def projects = (@projects ||= {})[I18n.locale] ||= tailor("Project", @base_cv.projects, highlights_first: true)

  private

  def tailor(item_type, items, highlights_first: false)
    shown = items.filter_map do |item|
      case @variant.choice_for(item_type, item.id)
      when "hide" then nil
      when "highlight" then item.with(highlighted: true)
      else item
      end
    end
    highlights_first ? shown.partition(&:highlighted).flatten : shown
  end
end
