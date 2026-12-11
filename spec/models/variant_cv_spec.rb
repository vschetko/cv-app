require "rails_helper"

RSpec.describe VariantCv do
  include ActiveSupport::Testing::TimeHelpers

  subject(:cv) { described_class.new(base_cv, variant) }

  let(:base_cv) { BaseCv.new(profile:) }
  let(:profile) { create(:profile, summary_pl: "Polskie podsumowanie") }
  let(:variant) { create(:variant, company: "Acme Corp") }

  before do
    experience = create(:experience, company: "Analytical Engines")
    create(:role, experience:, title: "Lead", start_on: Date.new(2020, 3), end_on: nil)
    create(:language, name_en: "English", level: "native", position: 1)
  end

  it "shows the Base CV where the Variant changes nothing" do
    expect(cv.profile).to eq(base_cv.profile)
    expect(cv.summary).to eq("English summary")
    expect(cv.sections).to eq(base_cv.sections)
    expect(cv.experiences).to eq(base_cv.experiences)
    expect(cv.updated_on).to eq(base_cv.updated_on)
  end

  it "replaces the summary, in the current locale, falling back to English and then to the Base CV's" do
    variant.update!(summary_en: "Tailored for Acme.")
    expect(cv.summary).to eq("Tailored for Acme.")
    I18n.with_locale(:pl) { expect(cv.summary).to eq("Tailored for Acme.") }

    variant.update!(summary_en: "", summary_pl: "Dla Acme.")
    expect(cv.summary).to eq("English summary")
    I18n.with_locale(:pl) { expect(cv.summary).to eq("Dla Acme.") }
  end

  it "adds the Why section right after the summary, only when it has a note" do
    expect(described_class.new(base_cv, variant).sections).not_to include("why")

    variant.update!(why_en: "Because of the trains.")

    expect(cv.why).to eq("Because of the trains.")
    expect(cv.company).to eq("Acme Corp")
    expect(cv.sections).to eq(%w[summary why experience languages])
  end

  it "replaces the email and adds a phone number, keeping the rest of the Profile" do
    variant.update!(email: "ada+acme@example.com", phone: "+48 (71) 600-100")

    expect(cv.profile).to have_attributes(email: "ada+acme@example.com", email_user: "ada+acme", phone: "+48 (71) 600-100",
      phone_uri: "tel:+4871600100", name: "Ada Lovelace", availability: base_cv.profile.availability)
    expect(base_cv.profile.phone).to be_nil
  end

  it "names the company and the job title in the Polish consent line, and has none in English" do
    expect(cv.recruitment_consent).to be_nil

    I18n.with_locale(:pl) do
      expect(described_class.new(base_cv, variant).recruitment_consent).to eq(
        "Wyrażam zgodę na przetwarzanie moich danych osobowych przez Acme Corp w celu przeprowadzenia procesu rekrutacji, zgodnie z RODO."
      )
      variant.update!(job_title: "Senior Ruby on Rails Engineer")
      expect(described_class.new(base_cv, variant).recruitment_consent).to eq(
        "Wyrażam zgodę na przetwarzanie moich danych osobowych przez Acme Corp w celu przeprowadzenia procesu rekrutacji " \
        "na stanowisko Senior Ruby on Rails Engineer, zgodnie z RODO."
      )
    end
  end

  it "dates the CV by the later of the Base CV's date and the Variant's last change" do
    travel_to(Time.zone.parse("2027-03-04 10:00")) { variant.touch }
    expect(cv.updated_on).to eq(Date.new(2027, 3, 4))

    travel_to(Time.zone.parse("2020-01-01 10:00")) { variant.touch }
    expect(described_class.new(base_cv, variant).updated_on).to eq(base_cv.updated_on)
  end

  it "keeps the current job from the Base CV" do
    expect(cv.current_role.title).to eq("Lead")
    expect(cv.current_experience.company).to eq("Analytical Engines")
  end

  describe "Highlight and Hide" do
    let!(:older) { create(:experience, company: "Babbage & Co").tap { create(:role, experience: it, start_on: Date.new(2015, 1), end_on: Date.new(2017, 12)) } }
    let!(:backend) { create(:skill_group, name_en: "Backend", position: 1, skills: %w[Ruby Go Rust].map { build(:skill, skill_group: nil, name_en: it) }) }
    let!(:data) { create(:skill_group, name_en: "Data", position: 2) }
    let!(:projects) { %w[Engine Notes Mill].map { create(:project, name_en: it) } }

    def choose(item, choice) = variant.choices.create!(item_type: item.class.name, item_id: item.id, choice:)
    def skill(name) = Skill.find_by!(name_en: name)
    def skill_names = cv.skill_groups.to_h { [ it.name, it.skills.map(&:name) ] }

    it "hides an Experience, a Skill and a Project" do
      choose(older, "hide")
      choose(skill("Go"), "hide")
      choose(projects.second, "hide")

      expect(cv.experiences.map(&:company)).to eq([ "Analytical Engines" ])
      expect(skill_names).to eq("Backend" => %w[Ruby Rust], "Data" => %w[PostgreSQL])
      expect(cv.projects.map(&:name)).to eq(%w[Engine Mill])
      expect([ *cv.experiences, *cv.skill_groups.flat_map(&:skills), *cv.projects ]).to all(have_attributes(highlighted: false))
    end

    it "moves highlighted Skills and Projects to the top, in the Base CV's order, and marks them" do
      choose(skill("Rust"), "highlight")
      choose(skill("Go"), "highlight")
      choose(projects.third, "highlight")

      expect(skill_names).to eq("Backend" => %w[Go Rust Ruby], "Data" => %w[PostgreSQL])
      expect(cv.skill_groups.first.skills.map(&:highlighted)).to eq([ true, true, false ])
      expect(cv.projects.map { [ it.name, it.highlighted ] }).to eq([ [ "Mill", true ], [ "Engine", false ], [ "Notes", false ] ])
    end

    it "keeps highlighted Experiences in date order" do
      choose(older, "highlight")

      expect(cv.experiences.map { [ it.company, it.highlighted ] }).to eq([ [ "Analytical Engines", false ], [ "Babbage & Co", true ] ])
    end

    it "drops a skill group, and a section, left with nothing shown" do
      choose(data.skills.first, "hide")
      Experience.find_each { choose(it, "hide") }
      projects.each { choose(it, "hide") }

      expect(skill_names).to eq("Backend" => %w[Ruby Go Rust])
      expect(cv.sections).to eq(%w[summary skills languages])
      backend.skills.each { choose(it, "hide") }
      expect(described_class.new(base_cv, variant.reload).sections).to eq(%w[summary languages])
    end

    it "keeps the current job and the Availability from the Base CV when its Experience is hidden" do
      choose(Experience.find_by!(company: "Analytical Engines"), "hide")

      expect(cv.current_experience.company).to eq("Analytical Engines")
      expect(cv.profile.availability).to eq(base_cv.profile.availability)
    end

    it "ignores choices whose Base CV row is gone" do
      variant.choices.create!(item_type: "Skill", item_id: 999_999, choice: "highlight")
      variant.choices.create!(item_type: "Project", item_id: 999_999, choice: "hide")

      expect(cv.skill_groups).to eq(base_cv.skill_groups)
      expect(cv.projects).to eq(base_cv.projects)
    end

    it "applies a choice again once a Revision restore brings its row back" do
      choose(skill("Go"), "highlight")
      revision = Revision.record_current
      skill("Go").destroy!

      expect(described_class.new(BaseCv.new(profile:), variant.reload).skill_groups.first.skills.map(&:name)).to eq(%w[Ruby Rust])

      Revision.restore(revision)

      restored = described_class.new(BaseCv.new(profile:), variant.reload).skill_groups.first.skills
      expect(restored.map { [ it.name, it.highlighted ] }).to eq([ [ "Go", true ], [ "Ruby", false ], [ "Rust", false ] ])
    end
  end
end
