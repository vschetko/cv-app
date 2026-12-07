Sentry.init do |config|
  config.dsn = Rails.application.credentials.dig(:sentry, :dsn) if Rails.env.production?
  config.release = ENV["KAMAL_VERSION"].presence
  config.send_default_pii = false
  config.auto_session_tracking = false
end
