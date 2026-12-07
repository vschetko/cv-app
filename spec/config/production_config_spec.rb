require "rails_helper"
require "json"
require "open3"

# Boots the real production configuration in a separate process, because the
# test process can only load the test environment. Requests use static files
# and 404s, so no database, credentials or compiled assets are needed.
RSpec.describe "Production configuration" do
  let(:probe_script) { <<~'RUBY' }
    app = Rack::MockRequest.new(Rails.application)
    result = ARGV.to_h do |line|
      host, path = line.split(" ", 2)
      response = app.get(path, "HTTP_HOST" => host)
      [ line, { "status" => response.status, "robots" => response.headers["x-robots-tag"] } ]
    end
    puts "PROBE #{result.to_json}"
  RUBY

  def probe(app_host, *requests)
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "APP_HOST" => app_host }
    output, status = Open3.capture2e(env, "bin/rails", "runner", probe_script, *requests, chdir: Rails.root.to_s)
    expect(status).to be_success, output

    JSON.parse(output.lines.grep(/\APROBE /).last.delete_prefix("PROBE "))
  end

  it "keeps Staging out of search engines and answers only for its own host" do
    result = probe("staging.shchetkov.dev",
      "staging.shchetkov.dev /robots.txt", "staging.shchetkov.dev /no/such/page", "shchetkov.dev /robots.txt")

    expect(result["staging.shchetkov.dev /robots.txt"]).to eq("status" => 200, "robots" => "noindex")
    expect(result["staging.shchetkov.dev /no/such/page"]).to eq("status" => 404, "robots" => "noindex")
    expect(result["shchetkov.dev /robots.txt"]).to include("status" => 403)
  end

  it "lets search engines index production, which answers only for shchetkov.dev" do
    result = probe(nil, "shchetkov.dev /robots.txt", "staging.shchetkov.dev /robots.txt")

    expect(result["shchetkov.dev /robots.txt"]).to eq("status" => 200, "robots" => nil)
    expect(result["staging.shchetkov.dev /robots.txt"]).to include("status" => 403)
  end
end
