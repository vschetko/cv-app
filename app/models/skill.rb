class Skill < ApplicationRecord
  include Translated

  translates :name

  belongs_to :skill_group, touch: true, inverse_of: :skills

  validates :name_en, presence: true
  validates :position, numericality: { only_integer: true }
end
