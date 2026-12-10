class Link < ApplicationRecord
  ICONS = %w[linkedin github].freeze
  URL_FORMAT = %r{\Ahttps?://[^\s/]+\S*\z}i

  belongs_to :profile, touch: true

  normalizes :icon, with: ->(icon) { icon.presence }

  validates :label, :display, presence: true
  validates :url, format: { with: URL_FORMAT }
  validates :icon, inclusion: { in: ICONS }, allow_nil: true
  validates :position, numericality: { only_integer: true }
end
