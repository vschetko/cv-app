class Profile < ApplicationRecord
  include Translated

  AVAILABILITIES = %w[open_to_work open_to_offers employed].freeze

  translates :headline, :location, :work_setup, :summary, :meta_description

  enum :availability, AVAILABILITIES.index_with(&:itself), validate: true

  has_many :links, -> { order(:position) }, dependent: :destroy, inverse_of: :profile
  accepts_nested_attributes_for :links, allow_destroy: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :first_name, :last_name, :headline_en, :location_en, :work_setup_en, :summary_en, :meta_description_en,
            presence: true
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validate :employed_needs_current_role

  def self.instance = first!

  def name = "#{first_name} #{last_name}"

  private

  def employed_needs_current_role
    return unless employed? && availability_changed?

    errors.add(:availability, :employed_without_current_role) unless Role.current.exists?
  end
end
