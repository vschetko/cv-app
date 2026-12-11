class ErrorsController < ApplicationController
  allow_unauthenticated_access

  def show
    status = params[:code].to_i
    respond_to do |format|
      format.html do
        @not_found = status == 404
        @owner_name = owner_name
        render status:
      end
      format.any { head status }
    end
  end

  private

  def owner_name
    Profile.first&.name
  rescue ActiveRecord::ActiveRecordError
    nil
  end

  def switch_locale(&action)
    locale = request.get_header("action_dispatch.original_path").to_s.match?(%r{\A/pl(/|\z)}) ? :pl : I18n.default_locale
    I18n.with_locale(locale, &action)
  end
end
