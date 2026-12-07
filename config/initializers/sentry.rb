Sentry.init do |config|
  config.dsn = Rails.env.production? ? Rails.application.credentials.dig(:sentry, :dsn) : nil
  config.release = ENV["KAMAL_VERSION"].presence
  config.send_default_pii = false
  config.auto_session_tracking = false
end
