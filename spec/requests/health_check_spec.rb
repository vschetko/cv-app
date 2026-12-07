require "rails_helper"

RSpec.describe "Health check", type: :request do
  it "responds 200 on /up, with no Sentry DSN configured" do
    expect(Sentry.configuration.dsn).to be_nil

    get rails_health_check_path

    expect(response).to have_http_status(:ok)
  end
end
