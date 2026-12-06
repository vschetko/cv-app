require "rails_helper"

RSpec.describe "Sitemap and robots.txt", type: :request do
  it "lists both language versions, each with its alternates and last change" do
    get "/sitemap.xml"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("application/xml")

    xml = Nokogiri::XML(response.body)
    ns = { "s" => "http://www.sitemaps.org/schemas/sitemap/0.9", "x" => "http://www.w3.org/1999/xhtml" }
    urls = xml.xpath("//s:url", ns)

    expect(urls.map { _1.at_xpath("s:loc", ns).text }).to eq([ "http://www.example.com/", "http://www.example.com/pl" ])
    urls.each do |url|
      expect(url.at_xpath("s:lastmod", ns).text).to eq(BaseCv.load.updated_on.iso8601)
      alternates = url.xpath("x:link", ns).to_h { [ _1["hreflang"], _1["href"] ] }
      expect(alternates).to eq(
        "en" => "http://www.example.com/", "pl" => "http://www.example.com/pl", "x-default" => "http://www.example.com/"
      )
    end
  end

  it "lets every crawler in and points to the sitemap" do
    robots = Rails.public_path.join("robots.txt").read

    expect(robots).to match(/^User-agent: \*\nAllow: \/$/)
    expect(robots).not_to match(/^Disallow: \S/)
    expect(robots).to include("Sitemap: https://shchetkov.dev/sitemap.xml")
  end
end
