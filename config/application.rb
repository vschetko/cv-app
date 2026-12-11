require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "action_controller/railtie"
require "action_view/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module CvApp
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks middleware])

    # The site is in English ("/") and Polish ("/pl").
    config.i18n.available_locales = [ :en, :pl ]
    config.i18n.default_locale = :en

    config.time_zone = "Warsaw"

    config.action_dispatch.default_headers.merge!(
      "X-Frame-Options" => "DENY",
      "Permissions-Policy" => "camera=(), microphone=(), geolocation=(), payment=(), usb=()"
    )

    # Errors from 500 up get the static public/500.html, with the app's default
    # headers and a policy for its inline styles; the app renders the others
    # (ErrorsController), with the Content Security Policy header and without
    # the failed request's parameters.
    static_errors = ActionDispatch::PublicExceptions.new(Rails.public_path)
    static_errors_policy = "default-src 'none'; style-src 'unsafe-inline'; img-src 'self'; " \
      "base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
    app_errors = ActionDispatch::ContentSecurityPolicy::Middleware.new(->(env) { routes.call(env) })
    config.exceptions_app = lambda do |env|
      if env["PATH_INFO"].delete_prefix("/").to_i >= 500
        status, headers, body = static_errors.call(env)
        default_headers = ActionDispatch::Response.default_headers.to_h.transform_keys(&:downcase)
        [ status, default_headers.merge(headers, "content-security-policy" => static_errors_policy), body ]
      else
        app_errors.call(env.except("CONTENT_TYPE", "CONTENT_LENGTH").merge("QUERY_STRING" => "", "rack.input" => StringIO.new))
      end
    end

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
