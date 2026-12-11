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

  attr_writer :item_choices

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }
  scope :with_visit_counts, -> { select(VISIT_COUNTS) }

  attribute :last_visit_at, :datetime

  normalizes :company, with: ->(company) { company.strip }
  normalizes :email, with: ->(email) { email.strip.downcase.presence }
  normalizes :phone, with: ->(phone) { phone.strip.presence }
  normalizes :job_title, with: ->(job_title) { job_title.strip.presence }

  validates :company, presence: true, uniqueness: { case_sensitive: false }
  validates :default_locale, inclusion: { in: LOCALES }
  validates :job_title, length: { maximum: 150 }
  validates :summary_en, :summary_pl, length: { maximum: 1_000 }
  validates :why_en, :why_pl, length: { maximum: 500 }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP, allow_nil: true }
  validates :phone, format: { with: PHONE_FORMAT, allow_nil: true }

  after_save :save_item_choices
  after_commit :refresh_cv_pdf, on: %i[create update], if: -> { saved_changes.any? }
  after_destroy_commit { CvPdf.remove_deleted_variants }

  def self.find_by_link_param(value)
    token = value.split("-").last if value.is_a?(String)
    find_by(token:) if token.present?
  end

  def link_param = "#{company.parameterize}-#{token}"

  def choice_for(item_type, item_id)
    @item_choices&.dig(item_type, item_id.to_s) ||
      choices.find { |choice| choice.item_type == item_type && choice.item_id == item_id }&.choice || "shown"
  end

  private

  def save_item_choices
    @item_choices&.slice(*VariantChoice::ITEM_TYPES)&.each do |item_type, items|
      rows = choices.where(item_type:).index_by(&:item_id)
      item_type.constantize.where(id: items.keys).ids.each do |item_id|
        choice = items[item_id.to_s]
        if choice == "shown"
          rows[item_id]&.destroy!
        elsif VariantChoice.choices.key?(choice)
          (rows[item_id] || VariantChoice.new(variant: self, item_type:, item_id:)).update!(choice:)
        end
      end
    end
  end

  def refresh_cv_pdf = CvPdf.refresh_later
end
