require "rails_helper"

RSpec.describe VariantChoice do
  include ActiveSupport::Testing::TimeHelpers

  let!(:variant) { create(:variant) }

  it "highlights or hides an Experience, a Skill or a Project" do
    %w[Experience Skill Project].product(%w[highlight hide]).each_with_index do |(item_type, choice), i|
      expect(variant.choices.build(item_type:, item_id: i, choice:)).to be_valid
    end
  end

  it "accepts no other item or choice" do
    choice = variant.choices.build(item_type: "Education", item_id: 1, choice: "bold")

    expect(choice).not_to be_valid
    expect(choice.errors).to include(:item_type, :choice)
  end

  it "keeps one choice per item" do
    variant.choices.create!(item_type: "Skill", item_id: 1, choice: "hide")
    duplicate = variant.choices.build(item_type: "Skill", item_id: 1, choice: "highlight")

    expect(duplicate).not_to be_valid
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "refers to an item by id only, so it outlives the item's row" do
    choice = variant.choices.create!(item_type: "Skill", item_id: 999_999, choice: "hide")

    expect(choice.reload.item_id).to eq(999_999)
  end

  it "moves the Variant's updated_at" do
    travel_to(1.day.from_now) do
      expect { variant.choices.create!(item_type: "Skill", item_id: 1, choice: "hide") }.to change { variant.reload.updated_at }
    end
  end

  it "re-renders the CV PDFs when it is added, changed or removed" do
    choice = nil

    expect { choice = variant.choices.create!(item_type: "Skill", item_id: 1, choice: "hide") }.to have_enqueued_job(CvPdfJob).at_least(:once)
    expect { choice.update!(choice: "highlight") }.to have_enqueued_job(CvPdfJob).at_least(:once)
    expect { choice.destroy! }.to have_enqueued_job(CvPdfJob).at_least(:once)
  end
end
