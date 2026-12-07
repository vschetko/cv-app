require "rails_helper"
require "sentry/test_helper"

RSpec.describe "Sentry error reporting" do
  let(:initializer) { Rails.root.join("config/initializers/sentry.rb") }

  def init_sentry_as(env, dsn:, version: nil, env_dsn: nil)
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new(env))
    allow(Rails.application.credentials).to receive(:dig).and_call_original
    allow(Rails.application.credentials).to receive(:dig).with(:sentry, :dsn).and_return(dsn)
    stub_const("ENV", ENV.to_h.merge("KAMAL_VERSION" => version, "SENTRY_DSN" => env_dsn))
    reload_sentry
  end

  def reload_sentry
    Sentry.close
    load initializer
  end

  after do
    RSpec::Mocks.space.reset_all
    reload_sentry
  end

  it "sends nothing in the test environment" do
    expect(Sentry.configuration.dsn).to be_nil
    expect(Sentry.configuration.sending_allowed?).to be(false)
  end

  it "sends nothing in test, even when SENTRY_DSN is set" do
    init_sentry_as("test", dsn: nil, env_dsn: Sentry::TestHelper::DUMMY_DSN)

    expect(Sentry.configuration.sending_allowed?).to be(false)
  end

  it "sends nothing in development, even when the credentials hold a DSN" do
    init_sentry_as("development", dsn: Sentry::TestHelper::DUMMY_DSN, env_dsn: Sentry::TestHelper::DUMMY_DSN)

    expect(Sentry.configuration.sending_allowed?).to be(false)
  end

  it "sends nothing in production without a DSN" do
    init_sentry_as("production", dsn: nil)

    expect(Sentry.configuration.sending_allowed?).to be(false)
  end

  it "reports production errors under the deployed version" do
    init_sentry_as("production", dsn: Sentry::TestHelper::DUMMY_DSN, version: "v0.3.0")

    expect(Sentry.configuration.sending_allowed?).to be(true)
    expect(Sentry.configuration.release).to eq("v0.3.0")
    expect(Sentry.configuration.tracing_enabled?).to be(false)
    expect(Sentry.configuration.session_tracking?).to be(false)
  end

  describe "an event from a visitor's request" do
    include Sentry::TestHelper

    let(:visitor_ip) { "203.0.113.7" }
    let(:env) do
      Rack::MockRequest.env_for(
        "https://shchetkov.dev/pl?email=visitor@example.com",
        "REMOTE_ADDR" => visitor_ip,
        "HTTP_CF_CONNECTING_IP" => visitor_ip,
        "HTTP_TRUE_CLIENT_IP" => visitor_ip,
        "HTTP_X_FORWARDED_FOR" => visitor_ip,
        "HTTP_X_REAL_IP" => visitor_ip,
        "HTTP_COOKIE" => "theme=light; _cv_app_session=visitor-cookie",
        "HTTP_USER_AGENT" => "Mozilla/5.0",
        "HTTP_AUTHORIZATION" => "Bearer visitor-token",
        "HTTP_X_CSRF_TOKEN" => "visitor-csrf"
      )
    end

    before { setup_sentry_test }
    after { teardown_sentry_test }

    it "carries no IP address, cookies or query string" do
      Sentry.with_scope do |scope|
        scope.set_rack_env(env)
        Sentry.capture_exception(RuntimeError.new("boom"))
      end

      event = sentry_events.last.to_h
      expect(event.dig(:user, :ip_address)).to be_nil
      expect(event[:request][:url]).to eq("https://shchetkov.dev/pl")
      expect(event[:request][:headers]).to include("User-Agent" => "Mozilla/5.0")

      payload = event.to_json
      expect(payload).not_to include(visitor_ip)
      expect(payload).not_to include("visitor-cookie")
      expect(payload).not_to include("theme=light")
      expect(payload).not_to include("visitor@example.com")
    end

    it "filters secret-looking headers" do
      Sentry.with_scope do |scope|
        scope.set_rack_env(env)
        Sentry.capture_exception(RuntimeError.new("boom"))
      end

      headers = sentry_events.last.to_h[:request][:headers]
      expect(headers).to include("Authorization" => "[Filtered]", "X-Csrf-Token" => "[Filtered]")
      expect(headers.to_json).not_to include("visitor-token", "visitor-csrf")
    end
  end
end
