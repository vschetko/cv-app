# The sitemap for search engines (/sitemap.xml): each language version of the
# Base CV, with its last change and its alternates in the other languages.
class SitemapsController < ApplicationController
  allow_unauthenticated_access

  def show
    @cv = BaseCv.load
  end
end
