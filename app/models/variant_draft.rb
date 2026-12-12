class VariantDraft
  include ActiveModel::Model
  include ActiveModel::Attributes

  MAX_LENGTH = 20_000
  TEXT_KEYS = %w[company job_title default_locale summary_en summary_pl why_en why_pl].freeze
  KEYS = [ *TEXT_KEYS, "choices" ].freeze
  ITEMS = { "Experience" => [ Experience, :company ], "Skill" => [ Skill, :name_en ], "Project" => [ Project, :name_en ] }.freeze
  CHOICES = %w[highlight hide].freeze

  attribute :text, :string

  def variant
    @variant ||= Variant.new(data.slice(*TEXT_KEYS).merge(item_choices:))
  end

  def save
    check_types
    check_names if errors.empty?
    return false if errors.any?

    variant.save.tap { variant.errors.full_messages.each { errors.add(:base, it) } }
  end

  private

  def data
    @data ||= JSON.parse(text.to_s)
  end

  def choices = data.fetch("choices", {})

  def check_types
    return errors.add(:base, "The draft is longer than #{MAX_LENGTH.to_fs(:delimited)} characters") if text.to_s.length > MAX_LENGTH
    return errors.add(:base, "The draft isn't valid JSON") unless parsed?
    return errors.add(:base, "The draft must be a JSON object") unless data.is_a?(Hash)

    (data.keys - KEYS).each { |key| errors.add(:base, "Unknown key \"#{key}\"") }
    data.slice(*TEXT_KEYS).each { |key, value| errors.add(:base, "\"#{key}\" must be a string") unless value.is_a?(String) }
    return errors.add(:base, "\"choices\" must be an object") unless choices.is_a?(Hash)

    choices.each do |item_type, items|
      next errors.add(:base, "Unknown item type \"#{item_type}\": use #{VariantChoice::ITEM_TYPES.to_sentence(last_word_connector: ' or ')}") unless ITEMS.key?(item_type)
      next errors.add(:base, "\"#{item_type}\" must be an object") unless items.is_a?(Hash)

      items.each { |name, choice| errors.add(:base, "#{item_type} \"#{name}\" must be a string") unless choice.is_a?(String) }
    end
  end

  def check_names
    choices.each do |item_type, items|
      seen = {}
      items.each do |name, choice|
        if (first = seen[normalize(name)])
          errors.add(:base, "#{item_type} \"#{name}\" repeats \"#{first}\"")
        else
          seen[normalize(name)] = name
        end
        errors.add(:base, "#{item_type} \"#{name}\" isn't on the Base CV") unless ids_by_name(item_type).key?(normalize(name))
        errors.add(:base, "#{item_type} \"#{name}\": \"#{choice}\" isn't a choice: use highlight or hide") unless CHOICES.include?(choice)
      end
    end
  end

  def parsed?
    data
    true
  rescue JSON::ParserError
    false
  end

  def item_choices
    choices.to_h do |item_type, items|
      [ item_type, items.flat_map { |name, choice| ids_by_name(item_type).fetch(normalize(name)).map { [ it.to_s, choice ] } }.to_h ]
    end
  end

  def ids_by_name(item_type)
    @ids_by_name ||= {}
    @ids_by_name[item_type] ||= begin
      model, column = ITEMS.fetch(item_type)
      model.pluck(column, :id).group_by { normalize(it.first) }.transform_values { |rows| rows.map(&:last) }
    end
  end

  def normalize(name) = name.squish.downcase
end
