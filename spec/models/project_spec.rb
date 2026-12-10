require "rails_helper"

RSpec.describe Project do
  include ActiveSupport::Testing::TimeHelpers

  subject(:project) { build(:project) }

  it "is valid with an English name, an English description and a position, without a stack" do
    expect(project).to be_valid
  end

  it "needs an English name and an English description" do
    project.name_en = " "
    project.description_en = ""

    expect(project).not_to be_valid
    expect(project.errors).to include(:name_en, :description_en)
  end

  it "needs a whole-number position" do
    project.position = nil

    expect(project).not_to be_valid
    expect(project.errors).to include(:position)
  end

  it "takes an http(s) URL or none, and stores a blank one as none" do
    project.url = "  https://github.com/ada/engine "
    expect(project).to be_valid
    expect(project.url).to eq("https://github.com/ada/engine")

    project.url = " "
    expect(project).to be_valid
    expect(project.url).to be_nil

    project.url = "javascript:alert(1)"
    expect(project).not_to be_valid
    expect(project.errors).to include(:url)
  end

  it "reads its text in the current locale, falling back to English, and has no context when it is blank" do
    project.assign_attributes(name_en: "Notes", name_pl: "", context_en: "Internal", context_pl: "Wewnętrzny",
      description_en: "Annotates.", description_pl: "Adnotuje.")
    I18n.with_locale(:pl) { expect([ project.name, project.context, project.description ]).to eq(%w[Notes Wewnętrzny Adnotuje.]) }

    project.assign_attributes(context_en: " ", context_pl: "")
    expect(project.context).to be_nil
    I18n.with_locale(:pl) { expect(project.context).to be_nil }
  end

  it "lists the Projects and their stack in the Owner's order, and removes the stack with the Project" do
    second = create(:project, position: 2)
    first = create(:project, position: 1)
    create(:stack_item, project: first, name: "Go", position: 5)
    create(:stack_item, project: first, name: "React", position: 1)

    expect(described_class.ordered).to eq([ first, second ])
    expect(first.reload.stack_items.map(&:name)).to eq(%w[React Go])
    expect { first.destroy }.to change(StackItem, :count).by(-2)
  end

  it "moves its change time when a stack item changes" do
    item = create(:stack_item)

    travel_to(Time.zone.parse("2026-04-07 12:00")) { item.update!(name: "Rails") }

    expect(item.project.reload.updated_at.to_date).to eq(Date.new(2026, 4, 7))
  end
end
