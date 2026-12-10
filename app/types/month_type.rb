class MonthType < ActiveModel::Type::Date
  private

  def cast_value(value)
    if value.is_a?(String) && (match = value.strip.match(/\A(\d{4})-(\d{2})\z/))
      year, month = match.captures.map(&:to_i)
      Date.new(year, month) if Date.valid_date?(year, month, 1)
    else
      super&.beginning_of_month
    end
  end
end
