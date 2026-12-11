module VariantLink
  extend ActiveSupport::Concern

  included do
    before_action :set_variant
  end

  private

  def set_variant
    @variant = Variant.find_by_link_param(params[:for])
    return unless @variant

    response.headers["X-Robots-Tag"] = "noindex"
    response.cache_control.replace(private: true, no_store: true)
  end
end
