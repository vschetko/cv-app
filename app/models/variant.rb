class Variant < ApplicationRecord
  include Translated

  LOCALES = %w[en pl].freeze
  PHONE_FORMAT = /\A\+?[\d\s().-]{6,20}\z/
  VISIT_COUNTS = <<~SQL.squish.freeze
    variants.*,
    (SELECT COUNT(*) FROM variant_visits WHERE variant_id = variants.id AND NOT pdf) AS page_views,
    (SELECT COUNT(*) FROM variant_visits WHERE variant_id = variants.id AND pdf) AS pdf_downloads,
    (SELECT MAX(created_at) FROM variant_visits WHERE variant_id = variants.id) AS last_visit_at
  SQL

  translates :summary, :why

  has_secure_token
  has_many :choices, class_name: "VariantChoice", dependent: :delete_all
  has_many :visits, class_name: "VariantVisit", dependent: :delete_all

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :with_visit_counts, -> { select(VISIT_COUNTS) }

  attribute :last_visit_at, :datetime

  normalizes :company, with: ->(company) { company.strip }
  normalizes :email, with: ->(email) { email.strip.downcase.presence }
  normalizes :phone, with: ->(phone) { phone.strip.presence }

  validates :company, presence: true, uniqueness: { case_sensitive: false }
  validates :default_locale, inclusion: { in: LOCALES }
  validates :summary_en, :summary_pl, length: { maximum: 1_000 }
  validates :why_en, :why_pl, length: { maximum: 500 }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP, allow_nil: true }
  validates :phone, format: { with: PHONE_FORMAT, allow_nil: true }

  def self.find_by_link_param(value)
    token = value.split("-").last if value.is_a?(String)
    find_by(token:) if token.present?
  end

  def link_param = "#{company.parameterize}-#{token}"
end
