require "rails_helper"

RSpec.describe StackItem do
  subject(:item) { build(:stack_item) }

  it "is valid with a name and a position" do
    expect(item).to be_valid
  end

  it "needs a name" do
    item.name = " "

    expect(item).not_to be_valid
    expect(item.errors).to include(:name)
  end

  it "needs a whole-number position" do
    item.position = 1.5

    expect(item).not_to be_valid
  end
end
