module VariantLink
  extend ActiveSupport::Concern

  PREVIEW_AGENTS = /bot\b|headless|crawl|spider|preview|facebookexternalhit|slack|whatsapp|telegram|discord|skype|embedly/i

  included do
    before_action :set_variant
    after_action :record_visit
  end

  private

  def set_variant
    @variant = Variant.find_by_link_param(params[:for])
    return unless @variant

    response.headers["X-Robots-Tag"] = "noindex"
    response.cache_control.replace(private: true, no_store: true)
  end

  def record_visit
    return unless @variant && visit?

    VariantVisit.create!(variant: @variant, locale: I18n.locale, pdf: response.media_type == "application/pdf")
  rescue ActiveRecord::ActiveRecordError => error
    Sentry.capture_exception(error)
  end

  def visit?
    response.ok? && request.get? && !request.env["cv_pdf.renderer"] && !prefetch? &&
      request.user_agent.present? && !PREVIEW_AGENTS.match?(request.user_agent) && !authenticated?
  end

  def prefetch? = [ request.headers["Sec-Purpose"], request.headers["X-Sec-Purpose"] ].join.include?("prefetch")
end
