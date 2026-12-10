class Role < ApplicationRecord
  belongs_to :experience, touch: true

  attribute :start_on, MonthType.new
  attribute :end_on, MonthType.new

  scope :current, -> { where(end_on: nil) }

  validates :title, :start_on, presence: true
  validates :end_on, comparison: { greater_than_or_equal_to: :start_on, message: :before_start }, allow_nil: true, if: :start_on

  def current? = end_on.nil?
end
