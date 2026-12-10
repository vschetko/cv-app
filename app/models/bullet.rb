class Bullet < ApplicationRecord
  include Translated

  translates :text

  belongs_to :experience, touch: true

  validates :text_en, presence: true
  validates :position, numericality: { only_integer: true }
end
