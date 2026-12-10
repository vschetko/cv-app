class Admin::EducationsController < Admin::BaseController
  FIELDS = %i[degree_en degree_pl school_en school_pl start_year end_year].freeze

  before_action :set_form

  def show
  end

  def update
    if @form.update(params.fetch(:education, {}).permit(*@form.permitted))
      CvPdf.refresh_later
      redirect_to admin_education_path, notice: "Saved"
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def set_form
    @form = SectionForm.new(Education.newest_first, fields: FIELDS)
  end
end
