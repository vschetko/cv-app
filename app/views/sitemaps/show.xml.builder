# Each URL lists every language version and x-default, itself included, like
# the hreflang links in the page head (docs/cv-format.md, section 3).
xml.instruct!
urls = cv_urls
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9", "xmlns:xhtml": "http://www.w3.org/1999/xhtml" do
  urls.each_value do |url|
    xml.url do
      xml.loc url
      xml.lastmod @cv.updated_on.iso8601
      urls.each do |locale, alternate|
        xml.tag! "xhtml:link", rel: "alternate", hreflang: locale, href: alternate
      end
      xml.tag! "xhtml:link", rel: "alternate", hreflang: "x-default", href: cv_url(I18n.default_locale)
    end
  end
end
