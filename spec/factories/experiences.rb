FactoryBot.define do
  factory :experience do
    company { "Analytical Engines" }
    location_en { "Remote" }
  end

  factory :role do
    experience
    title { "Engineer" }
    start_on { Date.new(2020, 3) }
    end_on { Date.new(2022, 6) }
  end

  factory :bullet do
    experience
    text_en { "Built the engine." }
    sequence(:position)
  end
end
