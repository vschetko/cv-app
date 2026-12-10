FactoryBot.define do
  factory :profile do
    first_name { "Ada" }
    last_name { "Lovelace" }
    email { "ada@example.com" }
    availability { "open_to_work" }
    headline_en { "Engineer" }
    location_en { "London" }
    work_setup_en { "Remote" }
    summary_en { "English summary" }
    meta_description_en { "Ada, an engineer in London." }
  end

  factory :link do
    profile
    label { "GitHub" }
    url { "https://github.com/ada" }
    display { "github.com/ada" }
    icon { "github" }
    sequence(:position)
  end
end
