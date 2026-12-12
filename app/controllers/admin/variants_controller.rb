class Admin::VariantsController < Admin::BaseController
  NEW_FIELDS = %i[company default_locale].freeze
  FIELDS = [ *NEW_FIELDS, :job_title, :summary_en, :summary_pl, :why_en, :why_pl, :email, :phone ].freeze

  before_action :set_variant, only: %i[show update destroy regenerate_link]

  def index
    @variant = Variant.new
    @draft = VariantDraft.new
    set_variants
  end

  def show
  end

  def create
    @variant = Variant.new(params.expect(variant: NEW_FIELDS))
    if @variant.save
      redirect_to admin_variant_path(@variant), notice: "Added #{@variant.company}. Tailor it and copy its link here."
    else
      @draft = VariantDraft.new
      set_variants
      render :index, status: :unprocessable_content
    end
  end

  def draft
    @draft = VariantDraft.new(params.expect(variant_draft: [ :text ]))
    if @draft.save
      redirect_to admin_variant_path(@draft.variant), notice: "Drafted #{@draft.variant.company}. Review it before you send its link."
    else
      @variant = Variant.new
      set_variants
      render :index, status: :unprocessable_content
    end
  end

  def update
    attributes = params.expect(variant: [ *FIELDS, choices: {} ])
    if @variant.update(attributes.except(:choices).merge(item_choices: attributes[:choices].to_h))
      redirect_to admin_variant_path(@variant), notice: "Saved"
    else
      @saved_variant = Variant.find(@variant.id)
      render :show, status: :unprocessable_content
    end
  end

  def regenerate_link
    @variant.regenerate_token
    redirect_to admin_variant_path(@variant), notice: "Made a new link. The old one now shows the Base CV.", status: :see_other
  end

  def destroy
    @variant.destroy!
    redirect_to admin_variants_path, notice: "Deleted #{@variant.company}", status: :see_other
  end

  private

  def set_variant
    @variant = Variant.with_visit_counts.find(params[:id])
  end

  def set_variants
    @variants = Variant.with_visit_counts.newest_first
  end
end
