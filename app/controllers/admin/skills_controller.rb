class Admin::SkillsController < Admin::BaseController
  FIELDS = [ :name_en, :name_pl, :position, { skills_attributes: %i[id name_en name_pl position _destroy] } ].freeze

  before_action :set_form

  def show
  end

  def update
    if @form.update(params.fetch(:skill_group, {}).permit(*@form.permitted))
      CvPdf.refresh_later
      redirect_to admin_skills_path, notice: "Saved"
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def set_form
    @form = SectionForm.new(SkillGroup.ordered.includes(:skills), fields: FIELDS, order_by: :position)
  end
end
