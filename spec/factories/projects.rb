FactoryBot.define do
  factory :project do
    name_en { "Engine" }
    description_en { "Computes tables." }
    sequence(:position)
  end

  factory :stack_item do
    project
    name { "Ruby" }
    sequence(:position)
  end
end
