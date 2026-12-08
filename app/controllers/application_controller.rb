class ApplicationController < ActionController::Base
  include Authentication

  # Every browser gets the CV: recruiters use whatever their phone or company
  # gives them, and the page reads as plain HTML and CSS (scripts only add
  # extras). Rails' `allow_browser versions: :modern` turned away Opera for
  # Android, whose version numbers trail its current Chromium engine (#42).
  # If the admin area needs modern browsers, guard only its controllers.

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  around_action :switch_locale

  private

  # The locale comes only from the URL ("/pl"), never from the browser's
  # language, so every language version has one stable address.
  def switch_locale(&action)
    I18n.with_locale(params[:locale] || I18n.default_locale, &action)
  end

  # English is the default and has no prefix.
  def default_url_options
    { locale: helpers.cv_locale_segment(I18n.locale) }.compact
  end
end
