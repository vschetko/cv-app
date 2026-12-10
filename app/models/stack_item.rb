class StackItem < ApplicationRecord
  belongs_to :project, touch: true, inverse_of: :stack_items

  validates :name, presence: true
  validates :position, numericality: { only_integer: true }
end
