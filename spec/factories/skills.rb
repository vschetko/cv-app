FactoryBot.define do
  factory :skill_group do
    name_en { "Data" }
    sequence(:position)

    after(:build) do |group|
      group.skills.build(name_en: "PostgreSQL", position: 0) if group.skills.empty?
    end
  end

  factory :skill do
    skill_group
    name_en { "MySQL" }
    sequence(:position, 1)
  end
end
