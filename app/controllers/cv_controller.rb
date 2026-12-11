class CvController < ApplicationController
  include VariantLink

  allow_unauthenticated_access

  def show
    @cv = BaseCv.load
    @cv = VariantCv.new(@cv, @variant) if @variant
  end
end
