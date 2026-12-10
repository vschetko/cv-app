class SectionForm
  include ActiveModel::Model

  attr_reader :rows

  delegate :model, to: :@scope
  delegate :model_name, to: :model

  validate :rows_are_valid

  def initialize(scope, fields:, order_by: nil)
    @scope = scope.all
    nested, fields = fields.partition { |field| field.is_a?(Hash) }
    @fields = fields.map(&:to_s)
    @nested = nested.reduce({}, :merge).stringify_keys
    @order_by = order_by
    @rows = @scope.to_a
    define_singleton_method(rows_name) { rows }
    define_singleton_method(:"#{rows_name}_attributes=") { |attributes| assign_rows(attributes) }
  end

  def rows_name = model_name.plural

  def permitted = [ { "#{rows_name}_attributes": [ :id, *@fields, :_destroy, @nested.presence ].compact } ]

  def update(attributes)
    assign_attributes(attributes)
    save
  end

  def save
    return false unless valid?

    model.transaction do
      rows.each { |row| row.marked_for_destruction? ? row.destroy! : row.save! }
    end
    rows.reject!(&:destroyed?)
    true
  end

  private

  def assign_rows(attributes)
    attributes = attributes.values if attributes.respond_to?(:values)
    attributes.each do |row_attributes|
      row_attributes = row_attributes.to_h.with_indifferent_access
      destroy = ActiveModel::Type::Boolean.new.cast(row_attributes[:_destroy])
      row = row_attributes[:id].present? ? find_row(row_attributes[:id]) : (build_row unless destroy)
      next unless row

      row.assign_attributes(row_attributes.slice(*@fields, *@nested.keys))
      row.mark_for_destruction if destroy
    end
    rows.sort_by!.with_index { |row, index| [ row.public_send(@order_by).to_i, index ] } if @order_by
  end

  def find_row(id)
    rows.find { |row| row.id.to_s == id.to_s } ||
      raise(ActiveRecord::RecordNotFound.new("Couldn't find #{model.name} with id=#{id}", model.name, :id, id))
  end

  def build_row = @scope.new.tap { |row| rows << row }

  def rows_are_valid
    rows.reject(&:marked_for_destruction?).each.with_index(1) do |row, number|
      next if row.valid?

      row.errors.full_messages.each { |message| errors.add(:base, "#{model_name.human} #{number}: #{message}") }
    end
  end
end
