require "rails_helper"
require Rails.root.join("lib/middleware/robots_noindex")

RSpec.describe RobotsNoindex do
  def request(status)
    app = ->(_env) { [ status, { "content-type" => "text/plain", "cache-control" => "no-store" }, [ "body" ] ] }
    Rack::MockRequest.new(described_class.new(app)).get("/")
  end

  it "tells search engines not to index a page" do
    response = request(200)

    expect(response.status).to eq(200)
    expect(response.headers["x-robots-tag"]).to eq("noindex")
  end

  it "covers error responses too" do
    expect(request(404).headers["x-robots-tag"]).to eq("noindex")
  end

  it "leaves the rest of the response alone" do
    response = request(200)

    expect(response.headers).to include("content-type" => "text/plain", "cache-control" => "no-store")
    expect(response.body).to eq("body")
  end
end
