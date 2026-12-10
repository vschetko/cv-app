require "rails_helper"

RSpec.describe MonthType do
  subject(:type) { described_class.new }

  it "reads a month field's YYYY-MM value as the first day of that month" do
    expect(type.cast("2026-03")).to eq(Date.new(2026, 3, 1))
    expect(type.cast(" 2026-11 ")).to eq(Date.new(2026, 11, 1))
  end

  it "moves any date to the first day of its month" do
    expect(type.cast(Date.new(2026, 3, 17))).to eq(Date.new(2026, 3, 1))
    expect(type.cast("2026-03-17")).to eq(Date.new(2026, 3, 1))
  end

  it "reads a blank or impossible month as no date" do
    expect(type.cast("")).to be_nil
    expect(type.cast(nil)).to be_nil
    expect(type.cast("2026-13")).to be_nil
  end
end
