# The sitemap for search engines (/sitemap.xml): each language version of the
# Base CV, with its last change and its alternates in the other languages.
class SitemapsController < ApplicationController
  def show
    @cv = BaseCv.load
    @urls = { "en" => root_url(locale: nil), "pl" => root_url(locale: :pl) }
  end
end
