class VariantChoice < ApplicationRecord
  ITEM_TYPES = %w[Experience Skill Project].freeze

  belongs_to :variant, touch: true

  enum :choice, %w[highlight hide].index_with(&:itself), validate: true

  validates :item_type, inclusion: { in: ITEM_TYPES }
  validates :item_id, presence: true, uniqueness: { scope: %i[variant_id item_type] }

  after_commit { CvPdf.refresh_later }
end
