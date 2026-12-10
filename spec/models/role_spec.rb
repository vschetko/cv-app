require "rails_helper"

RSpec.describe Role do
  subject(:role) { build(:role) }

  it "is valid with a title and a start month" do
    role.end_on = nil

    expect(role).to be_valid
    expect(role).to be_current
  end

  %i[title start_on].each do |field|
    it "needs #{field}" do
      role.public_send("#{field}=", "")

      expect(role).not_to be_valid
      expect(role.errors).to include(field)
    end
  end

  it "takes months as YYYY-MM, as a month field sends them" do
    role.assign_attributes(start_on: "2023-06", end_on: "2026-12")

    expect(role).to have_attributes(start_on: Date.new(2023, 6, 1), end_on: Date.new(2026, 12, 1))
    expect(role).not_to be_current
  end

  it "says when a month can't be read, rather than leaving the Role without an end" do
    role.assign_attributes(start_on: "13/2023", end_on: "2024-13")

    expect(role).not_to be_valid
    expect(role.errors.full_messages)
      .to contain_exactly("Start month isn't a month: enter it as YYYY-MM", "End month isn't a month: enter it as YYYY-MM")
  end

  it "can't end before it starts, though it can end in the month it starts" do
    role.assign_attributes(start_on: "2023-06", end_on: "2023-05")
    expect(role).not_to be_valid
    expect(role.errors.full_messages).to include("End month can't be before the start month")

    role.end_on = "2023-06"
    expect(role).to be_valid
  end

  it "is checked by the database too" do
    role.save!

    expect { role.update_column(:end_on, Date.new(2019, 1, 1)) }.to raise_error(ActiveRecord::StatementInvalid, /CHECK constraint/)
  end

  it "finds the Roles that haven't ended" do
    current = create(:role, end_on: nil)
    create(:role)

    expect(described_class.current).to eq([ current ])
  end
end
