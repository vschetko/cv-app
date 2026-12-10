class Link < ApplicationRecord
  ICONS = %w[linkedin github].freeze

  belongs_to :profile, touch: true

  normalizes :icon, with: ->(icon) { icon.presence }

  validates :label, :display, presence: true
  validates :url, format: { with: %r{\Ahttps?://[^\s/]+\S*\z}i }
  validates :icon, inclusion: { in: ICONS }, allow_nil: true
  validates :position, numericality: { only_integer: true }
end
