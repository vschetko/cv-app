class Admin::ExperiencesController < Admin::BaseController
  FIELDS = %i[company location_en location_pl].freeze
  PERMITTED = [
    *FIELDS,
    roles_attributes: [ [ :id, :title, :start_on, :end_on, :_destroy ] ],
    bullets_attributes: [ [ :id, :text_en, :text_pl, :position, :_destroy ] ]
  ].freeze

  before_action :set_experience, only: %i[show update destroy]

  def index
    @experience = Experience.new
    set_experiences
  end

  def show
  end

  def create
    @experience = Experience.new(params.expect(experience: FIELDS))
    if @experience.save
      CvPdf.refresh_later
      redirect_to admin_experience_path(@experience), notice: "Added #{@experience.company}. Add its Roles and bullets here."
    else
      set_experiences
      render :index, status: :unprocessable_content
    end
  end

  def update
    if @experience.update(params.expect(experience: PERMITTED))
      CvPdf.refresh_later
      redirect_to admin_experience_path(@experience), notice: "Saved"
    else
      render :show, status: :unprocessable_content
    end
  end

  def destroy
    @experience.destroy!
    CvPdf.refresh_later
    redirect_to admin_experiences_path, notice: "Deleted #{@experience.company}", status: :see_other
  end

  private

  def set_experience
    @experience = Experience.find(params[:id])
  end

  def set_experiences
    @experiences = Experience.newest_first.includes(:roles)
  end
end
