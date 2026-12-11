class VariantVisit < ApplicationRecord
  belongs_to :variant

  scope :latest, -> { order(created_at: :desc, id: :desc).limit(20) }
end
