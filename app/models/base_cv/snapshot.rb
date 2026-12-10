module BaseCv::Snapshot
  FORMAT = 1
  UPGRADES = {}.freeze
  SECTIONS = {
    "profile" => { model: "Profile", children: { "links" => "Link" } },
    "experiences" => { model: "Experience", children: { "roles" => "Role", "bullets" => "Bullet" } },
    "education" => { model: "Education", children: {} },
    "skill_groups" => { model: "SkillGroup", children: { "skills" => "Skill" } },
    "languages" => { model: "Language", children: {} },
    "projects" => { model: "Project", children: { "stack_items" => "StackItem" } }
  }.freeze
  IGNORED_COLUMNS = %w[created_at updated_at singleton].freeze

  Error = Class.new(StandardError)

  module_function

  def models = SECTIONS.values.flat_map { |section| [ section[:model], *section[:children].values ] }.map(&:constantize)

  def capture
    data = SECTIONS.to_h do |key, section|
      parents = section[:model].constantize.order(:id).to_a
      rows = parents.map do |parent|
        row = attributes(parent, section[:model])
        section[:children].each do |association, child_model|
          row[association] = parent.public_send(association).reorder(:id).map { |child| attributes(child, child_model, parent: section[:model]) }
        end
        row
      end
      [ key, rows ]
    end
    JSON.parse({ "format" => FORMAT, **data }.to_json)
  end

  def restore(data)
    data = upgrade(data)
    ApplicationRecord.transaction do
      SECTIONS.each do |key, section|
        model = section[:model].constantize
        rows = data.fetch(key)
        model.where.not(id: rows.pluck("id")).destroy_all
        rows.each do |row|
          parent = save(model, row.except(*section[:children].keys))
          section[:children].each do |association, child_model|
            restore_children(child_model.constantize, foreign_key(section[:model]), parent.id, row.fetch(association))
          end
        end
        section[:children].each do |association, child_model|
          child_model.constantize.where.not(id: rows.flat_map { it.fetch(association) }.pluck("id")).delete_all
        end
      end
    end
  end

  def upgrade(data)
    format = data.fetch("format")
    raise Error, "Snapshot format #{format} is newer than #{FORMAT}" if format > FORMAT

    until format == FORMAT
      upgrade = UPGRADES.fetch(format) { raise Error, "No upgrade from snapshot format #{format}" }
      data = upgrade.call(data)
      format = data.fetch("format")
    end
    data
  end

  def attributes(record, model, parent: nil)
    record.attributes.except(*IGNORED_COLUMNS, *(foreign_key(parent) if parent))
  end

  def foreign_key(model) = "#{model.underscore}_id"

  def restore_children(model, foreign_key, parent_id, rows)
    rows.each { |row| save(model, row.merge(foreign_key => parent_id)) }
  end

  def save(model, row)
    model.find_or_initialize_by(id: row.fetch("id")).tap do |record|
      record.assign_attributes(row)
      record.save!(validate: false, touch: false)
    end
  end
end
