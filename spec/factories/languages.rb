FactoryBot.define do
  factory :language do
    name_en { "German" }
    level { "b1" }
    sequence(:position)
  end
end
