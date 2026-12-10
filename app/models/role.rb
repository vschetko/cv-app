class Role < ApplicationRecord
  belongs_to :experience, touch: true

  attribute :start_on, MonthType.new
  attribute :end_on, MonthType.new

  scope :current, -> { where(end_on: nil) }

  validates :title, presence: true
  validates :start_on, presence: true, unless: -> { start_on_before_type_cast.present? }
  validate :months_are_readable
  validates :end_on, comparison: { greater_than_or_equal_to: :start_on, message: :before_start }, allow_nil: true, if: :start_on

  def current? = end_on.nil?

  private

  def months_are_readable
    %i[start_on end_on].each do |attribute|
      if public_send(attribute).nil? && read_attribute_before_type_cast(attribute).present?
        errors.add(attribute, :not_a_month)
      end
    end
  end
end
