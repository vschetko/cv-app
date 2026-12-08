class CvController < ApplicationController
  allow_unauthenticated_access

  def show
    @cv = BaseCv.load
  end
end
