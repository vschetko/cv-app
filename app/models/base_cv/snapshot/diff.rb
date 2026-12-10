class BaseCv::Snapshot::Diff
  SECTION_NAMES = {
    "profile" => "Profile", "experiences" => "Experience", "education" => "Education",
    "skill_groups" => "Skills", "languages" => "Languages", "projects" => "Projects"
  }.freeze
  ITEM_NAMES = {
    "links" => "Link", "roles" => "Role", "bullets" => "Bullet", "skills" => "Skill", "stack_items" => "Stack item"
  }.freeze
  LABEL_FIELDS = %w[company name_en title label degree_en name text_en].freeze
  SUMMARY_SIZE = 3

  Change = Data.define(:section, :item, :field, :before, :after) do
    def kind
      if field then :changed
      elsif before.nil? then :added
      else :removed
      end
    end

    def label
      where = [ section, item ].compact.join(" · ")
      kind == :changed ? "#{where}: #{field}" : "#{where}: #{kind}"
    end
  end

  def initialize(from, to)
    @from = from && BaseCv::Snapshot.upgrade(from)
    @to = BaseCv::Snapshot.upgrade(to)
  end

  def changes
    @changes ||= BaseCv::Snapshot::SECTIONS.flat_map do |key, section|
      before = @from ? @from.fetch(key) : []
      compare(SECTION_NAMES.fetch(key), nil, nil, before, @to.fetch(key), section[:children].keys)
    end
  end

  def empty? = changes.empty?

  def summary
    return "Imported the Base CV" if @from.nil?

    labels = changes.map(&:label).uniq
    shown = labels.first(SUMMARY_SIZE).join("; ")
    labels.size > SUMMARY_SIZE ? "#{shown}; and #{labels.size - SUMMARY_SIZE} more" : shown
  end

  private

  def compare(section, parent, kind, before_rows, after_rows, children)
    before_by_id = before_rows.index_by { it.fetch("id") }
    after_by_id = after_rows.index_by { it.fetch("id") }
    (before_by_id.keys | after_by_id.keys).flat_map do |id|
      before = before_by_id[id]
      after = after_by_id[id]
      item = item_label(parent, kind, before || after, section)
      if before.nil? || after.nil?
        [ Change.new(section:, item:, field: nil, before: before && label(before), after: after && label(after)) ]
      else
        fields(section, item, before.except(*children), after.except(*children)) +
          children.flat_map { |child| compare(section, item, ITEM_NAMES.fetch(child), before.fetch(child), after.fetch(child), []) }
      end
    end
  end

  def fields(section, item, before, after)
    (before.keys | after.keys).reject { it == "id" || before[it] == after[it] }.map do |field|
      Change.new(section:, item:, field: field_name(field), before: before[field], after: after[field])
    end
  end

  def item_label(parent, kind, row, section)
    return if section == "Profile" && kind.nil?

    own = [ kind, label(row).truncate(40) ].compact.join(" ")
    [ parent, own ].compact.join(" · ")
  end

  def label(row) = LABEL_FIELDS.lazy.map { row[it] }.find(&:present?).to_s

  def field_name(field)
    if field == "position"
      "Order"
    elsif (match = field.match(/\A(.+)_(en|pl)\z/))
      "#{match[1].humanize} (#{match[2].upcase})"
    else
      field.humanize
    end
  end
end
