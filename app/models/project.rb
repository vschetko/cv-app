class Project < ApplicationRecord
  include Translated

  translates :name, :context, :description

  has_many :stack_items, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :project
  accepts_nested_attributes_for :stack_items, allow_destroy: true

  scope :ordered, -> { order(:position, :id) }

  normalizes :context_en, :context_pl, :url, with: ->(text) { text.strip.presence }

  validates :name_en, :description_en, presence: true
  validates :url, format: { with: Link::URL_FORMAT }, allow_nil: true
  validates :position, numericality: { only_integer: true }

  after_destroy { Profile.first&.touch }
end
