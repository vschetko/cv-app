class CvController < ApplicationController
  def show
    @cv = BaseCv.load
  end
end
