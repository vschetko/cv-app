class Experience < ApplicationRecord
  include Translated

  translates :location

  has_many :roles, -> { order(start_on: :desc, id: :desc) }, dependent: :destroy, inverse_of: :experience
  has_many :bullets, -> { order(:position) }, dependent: :destroy, inverse_of: :experience
  accepts_nested_attributes_for :roles, :bullets, allow_destroy: true

  scope :newest_first, -> {
    left_joins(:roles).group(:id)
      .order(Arel.sql("MAX(roles.start_on) IS NOT NULL, MAX(roles.start_on) DESC, experiences.id DESC"))
  }

  validates :company, :location_en, presence: true
  validate :at_most_one_current_role

  after_destroy { Profile.first&.touch }

  private

  def at_most_one_current_role
    current = roles.reject(&:marked_for_destruction?).count(&:current?)
    errors.add(:base, :several_current_roles) if current > 1
  end
end
