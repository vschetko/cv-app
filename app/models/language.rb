class Language < ApplicationRecord
  include Translated

  LEVELS = %w[a1 a2 b1 b2 c1 c2 native].freeze

  translates :name

  scope :ordered, -> { order(:position, :id) }

  validates :name_en, presence: true
  validates :level, inclusion: { in: LEVELS }
  validates :position, numericality: { only_integer: true }

  after_destroy { Profile.first&.touch }

  def self.level_name(level) = I18n.t(level, scope: "cv.language_level")

  def level_name = self.class.level_name(level)
end
