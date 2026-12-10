class SkillGroup < ApplicationRecord
  include Translated

  translates :name

  has_many :skills, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :skill_group
  accepts_nested_attributes_for :skills, allow_destroy: true

  scope :ordered, -> { order(:position, :id) }

  validates :name_en, presence: true
  validates :position, numericality: { only_integer: true }
  validate :at_least_one_skill

  after_destroy { Profile.first&.touch }

  private

  def at_least_one_skill
    errors.add(:base, :no_skills) if skills.none? { |skill| !skill.marked_for_destruction? }
  end
end
