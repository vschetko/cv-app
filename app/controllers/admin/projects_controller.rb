class Admin::ProjectsController < Admin::BaseController
  FIELDS = [
    :name_en, :name_pl, :context_en, :context_pl, :description_en, :description_pl, :url, :position,
    { stack_items_attributes: %i[id name position _destroy] }
  ].freeze

  before_action :set_form

  def show
  end

  def update
    if @form.update(params.fetch(:project, {}).permit(*@form.permitted))
      CvPdf.refresh_later
      redirect_to admin_projects_path, notice: "Saved"
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def set_form
    @form = SectionForm.new(Project.ordered.includes(:stack_items), fields: FIELDS, order_by: :position)
  end
end
