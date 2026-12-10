class BaseCv::Import
  PROFILE_FIELDS = %w[first_name last_name email availability] +
    %w[headline location work_setup summary meta_description].flat_map { |field| [ "#{field}_en", "#{field}_pl" ] }
  LINK_FIELDS = %w[label url display icon].freeze

  def self.call(path = BaseCv::CONTENT_PATH) = new(YAML.safe_load_file(path)).call

  def initialize(content)
    @content = content
    @changed_at = Time.zone.parse(content.fetch("updated"))
  end

  def call
    imported = []
    ApplicationRecord.transaction do
      imported << "Profile" if import_profile
    end
    imported
  end

  private

  def import_profile
    return false if Profile.exists?

    data = @content.fetch("profile")
    Profile.no_touching do
      Profile.create!(**data.slice(*PROFILE_FIELDS).symbolize_keys, **timestamps,
        links_attributes: data.fetch("links", []).each_with_index.map do |link, position|
          { **link.slice(*LINK_FIELDS).symbolize_keys, position:, **timestamps }
        end)
    end
    true
  end

  def timestamps = { created_at: @changed_at, updated_at: @changed_at }
end
