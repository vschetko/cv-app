# The CV a Variant shows: the Base CV with the Variant's changes, answering
# what BaseCv answers.
class VariantCv
  SECTIONS = BaseCv::SECTIONS.to_a.insert(BaseCv::SECTIONS.keys.index("summary") + 1, [ "why", :why ]).to_h.freeze

  delegate :meta_description, :created_on, :current_experience, :current_role, :education, :languages, to: :@base_cv
  delegate :skill_groups, :experiences, :projects, to: :@base_cv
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

  def updated_on = [ @base_cv.updated_on, @variant.updated_at.to_date ].max
end
