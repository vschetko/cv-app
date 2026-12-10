class Admin::LanguagesController < Admin::BaseController
  FIELDS = %i[name_en name_pl level position].freeze

  before_action :set_form

  def show
  end

  def update
    if @form.update(params.fetch(:language, {}).permit(*@form.permitted))
      CvPdf.refresh_later
      redirect_to admin_languages_path, notice: "Saved"
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def set_form
    @form = SectionForm.new(Language.ordered, fields: FIELDS, order_by: :position)
  end
end
