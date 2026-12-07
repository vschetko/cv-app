require "rails_helper"
require "kamal"

# Staging shares the production server (ADR 0007). These checks keep the two
# Kamal destinations apart if either file is edited later.
RSpec.describe "Kamal configuration" do
  around do |example|
    saved = ENV.to_h.slice("DEPLOY_HOST", "KAMAL_DESTINATION")
    ENV["DEPLOY_HOST"] = "192.0.2.1"
    example.run
  ensure
    %w[DEPLOY_HOST KAMAL_DESTINATION].each { |key| ENV[key] = saved[key] }
  end

  def config(destination)
    Kamal::Configuration.create_from(config_file: Rails.root.join("config/deploy.yml"), destination:, version: "test")
  end

  def web_env(config) = config.role(:web).env("192.0.2.1").clear

  it "deploys production as cv_app on shchetkov.dev, uncapped" do
    production = config(nil)

    expect(production.service).to eq("cv_app")
    expect(production.role(:web).proxy.hosts).to eq([ "shchetkov.dev" ])
    expect(production.volume_args).to eq([ "--volume", "cv_app_storage:/rails/storage" ])
    expect(production.role(:web).option_args).to be_empty
    expect(web_env(production)).to include("APP_HOST" => "shchetkov.dev", "SENTRY_ENVIRONMENT" => "production")
  end

  it "deploys Staging as its own service, image and volume, with a memory cap" do
    staging = config("staging")

    expect(staging.service).to eq("cv_app_staging")
    expect(staging.absolute_image).to eq("localhost:5556/cv_app_staging:test")
    expect(staging.role(:web).proxy.hosts).to eq([ "staging.shchetkov.dev" ])
    expect(staging.all_hosts).to eq([ "192.0.2.1" ])
    expect(staging.volume_args).to eq([ "--volume", "cv_app_staging_storage:/rails/storage" ])
    expect(staging.registry.local_port).not_to eq(config(nil).registry.local_port)
    expect(staging.role(:web).option_args).to eq([ "--memory", "\"512m\"" ])
    expect(web_env(staging)).to include(
      "APP_HOST" => "staging.shchetkov.dev", "SENTRY_ENVIRONMENT" => "staging", "SOLID_QUEUE_IN_PUMA" => true
    )
  end

  it "gives Staging no tunnel token, so it can never start a second tunnel connector" do
    expect(Rails.root.join(".kamal/secrets.staging").read).not_to match(/^\s*TUNNEL_TOKEN\s*=/)
    expect(Rails.root.join(".kamal/secrets").read).to match(/^TUNNEL_TOKEN=/)
  end
end
