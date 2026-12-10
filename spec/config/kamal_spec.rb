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

  it "gives a new container 60 seconds to boot, for the CV PDF render on boot, in production and Staging" do
    expect([ config(nil), config("staging") ].map(&:deploy_timeout)).to eq([ 60, 60 ])
  end

  it "deploys Staging as its own service, image and volume, with a memory cap" do
    staging = config("staging")

    expect(staging.service).to eq("cv_app_staging")
    expect(staging.absolute_image).to eq("localhost:5556/cv_app_staging:test")
    expect(staging.role(:web).proxy.hosts).to eq([ "staging.shchetkov.dev" ])
    expect(staging.all_hosts).to eq([ "192.0.2.1" ])
    expect(staging.volume_args).to eq([ "--volume", "cv_app_staging_storage:/rails/storage" ])
    expect(staging.registry.local_port).not_to eq(config(nil).registry.local_port)
    expect(staging.role(:web).option_args).to eq([ "--memory", "\"768m\"" ])
    expect(web_env(staging)).to include(
      "APP_HOST" => "staging.shchetkov.dev", "SENTRY_ENVIRONMENT" => "staging", "SOLID_QUEUE_IN_PUMA" => true
    )
  end

  it "gives Staging no tunnel token, so it can never start a second tunnel connector" do
    expect(Rails.root.join(".kamal/secrets.staging").read).not_to match(/^\s*TUNNEL_TOKEN\s*=/)
    expect(Rails.root.join(".kamal/secrets").read).to match(/^TUNNEL_TOKEN=/)
  end

  describe "the litestream accessory" do
    let(:secret_keys) { %w[LITESTREAM_R2_ENDPOINT LITESTREAM_ACCESS_KEY_ID LITESTREAM_SECRET_ACCESS_KEY LITESTREAM_HEARTBEAT_URL] }

    it "replicates production's volume as the app's user, with a pinned image and its config file" do
      litestream = config(nil).accessory(:litestream)

      expect(litestream.image).to eq("litestream/litestream:0.5.19")
      expect(litestream.cmd).to eq("replicate -config /etc/litestream.yml")
      expect(litestream.option_args).to eq([ "--user", "\"1000:1000\"" ])
      expect(litestream.volume_args).to include("--volume", "cv_app_storage:/rails/storage")
      expect(litestream.volume_args.join(" ")).to include(":/etc/litestream.yml:ro")
      expect(litestream.env.secret_keys).to match_array(secret_keys)
    end

    it "gets its secrets in production but never in Staging, so Staging can't replicate" do
      production_secrets = Rails.root.join(".kamal/secrets").read
      staging_secrets = Rails.root.join(".kamal/secrets.staging").read

      secret_keys.each { |key| expect(production_secrets).to match(/^#{key}=/) }
      expect(staging_secrets).not_to match(/^\s*LITESTREAM_/)
    end

    it "is given its secrets by the Deploy workflow" do
      deploy_env = YAML.load_file(Rails.root.join(".github/workflows/deploy.yml"))
        .dig("jobs", "deploy", "steps").find { |step| step["name"] == "Deploy with Kamal" }["env"]

      secret_keys.each { |key| expect(deploy_env[key]).to eq("${{ secrets.#{key} }}") }
    end
  end
end

RSpec.describe "Litestream configuration" do
  let(:litestream) { YAML.load_file(Rails.root.join("config/litestream.yml")) }

  it "replicates only the primary production database, to the backups bucket" do
    primary = ActiveRecord::Base.configurations.configs_for(env_name: "production", name: "primary").database

    expect(litestream["dbs"].map { |db| db["path"] }).to eq([ "/rails/#{primary}" ])
    expect(litestream["dbs"].first["replica"]).to include("type" => "s3", "bucket" => "cv-app-backups", "region" => "auto")
  end

  it "keeps 7 days of daily snapshots" do
    expect(litestream["snapshot"]).to eq("interval" => "24h", "retention" => "168h")
  end

  it "reads the endpoint, keys and heartbeat URL from the environment only" do
    replica = litestream["dbs"].first["replica"]

    expect(replica["endpoint"]).to eq("${LITESTREAM_R2_ENDPOINT}")
    expect(replica["access-key-id"]).to eq("${LITESTREAM_ACCESS_KEY_ID}")
    expect(replica["secret-access-key"]).to eq("${LITESTREAM_SECRET_ACCESS_KEY}")
    expect(litestream["heartbeat-url"]).to eq("${LITESTREAM_HEARTBEAT_URL}")
  end
end
