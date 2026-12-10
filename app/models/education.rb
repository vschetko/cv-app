class Education < ApplicationRecord
  include Translated

  YEARS = 1900..2100

  translates :degree, :school

  scope :newest_first, -> { order(end_year: :desc, start_year: :desc, id: :desc) }

  validates :degree_en, :school_en, presence: true
  validates :start_year, :end_year, numericality: { only_integer: true, in: YEARS }
  validate :end_year_not_before_start_year

  after_destroy { Profile.first&.touch }

  private

  def end_year_not_before_start_year
    return unless start_year.is_a?(Integer) && end_year.is_a?(Integer) && end_year < start_year

    errors.add(:end_year, :before_start_year)
  end
end
