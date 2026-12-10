class Admin::ProfilesController < Admin::BaseController
  TRANSLATED_FIELDS = %i[headline location work_setup summary meta_description].freeze
  PERMITTED = [
    :first_name, :last_name, :email, :availability,
    *TRANSLATED_FIELDS.flat_map { |field| [ :"#{field}_en", :"#{field}_pl" ] },
    links_attributes: [ [ :id, :label, :url, :display, :icon, :position, :_destroy ] ]
  ].freeze

  before_action :set_profile

  def show
  end

  def update
    if @profile.update(params.expect(profile: PERMITTED))
      CvPdf.refresh_later
      redirect_to admin_profile_path, notice: "Saved"
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def set_profile
    @profile = Profile.instance
    @current_job = BaseCv.load(profile: @profile).current_job
  end
end
