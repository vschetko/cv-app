require "rails_helper"

RSpec.describe BaseCv do
  include ActiveSupport::Testing::TimeHelpers

  subject(:cv) { described_class.new(profile:) }

  let(:profile) do
    create(:profile, headline_pl: "Inżynierka", summary_pl: "", updated_at: Time.zone.parse("2026-01-10")).tap do |profile|
      create(:link, profile:, label: "LinkedIn", url: "https://linkedin.com/in/ada", display: "linkedin.com/in/ada", icon: "linkedin", position: 2)
      create(:link, profile:, label: "Blog", url: "https://ada.example.com", display: "ada.example.com", icon: nil, position: 1)
      profile.update_column(:updated_at, Time.zone.parse("2026-01-10"))
    end
  end

  let!(:experience) do
    travel_to Time.zone.parse("2025-01-01") do
      create(:experience, company: "Analytical Engines", location_en: "Remote").tap do |experience|
        create(:role, experience:, title: "Engineer", start_on: Date.new(2018, 1), end_on: Date.new(2020, 3))
        create(:role, experience:, title: "Lead", start_on: Date.new(2020, 3), end_on: nil)
        create(:bullet, experience:, text_en: "Built the engine.")
      end
    end
  end
  let(:current_role) { experience.roles.find_by!(title: "Lead") }

  it "reads the Profile from its record, in the current locale" do
    expect(cv.profile).to have_attributes(first_name: "Ada", last_name: "Lovelace", name: "Ada Lovelace", headline: "Engineer")
    I18n.with_locale(:pl) { expect(cv.profile.headline).to eq("Inżynierka") }
  end

  it "falls back to English when the Polish value is missing or empty" do
    I18n.with_locale(:pl) do
      expect(cv.profile.location).to eq("London")
      expect(cv.summary).to eq("English summary")
      expect(cv.meta_description).to eq("Ada, an engineer in London.")
      expect(cv.experiences.first.bullets).to eq([ "Built the engine." ])
    end
  end

  it "has the generic consent line in Polish only" do
    expect(cv.recruitment_consent).to be_nil
    I18n.with_locale(:pl) { expect(cv.recruitment_consent).to start_with("Wyrażam zgodę").and end_with("dla potrzeb procesu rekrutacji zgodnie z RODO.") }
  end

  it "splits the email address into its user and domain" do
    expect(cv.profile).to have_attributes(email_user: "ada", email_domain: "example.com")
  end

  it "lists the Links in the Owner's order" do
    expect(cv.profile.links.map(&:label)).to eq(%w[Blog LinkedIn])
    expect(cv.profile.links.last).to have_attributes(url: "https://linkedin.com/in/ada", display: "linkedin.com/in/ada", icon: "linkedin")
  end

  describe "Availability" do
    def availability(locale) = I18n.with_locale(locale) { described_class.new(profile:).profile.availability }

    it "says the Owner is open to work, in each language" do
      expect(availability(:en)).to have_attributes(state: "open_to_work", text: "Open to work", open_to_work?: true)
      expect(availability(:pl)).to have_attributes(state: "open_to_work", text: "Szukam pracy")
    end

    it "says the Owner is open to offers, in each language" do
      profile.update!(availability: "open_to_offers")

      expect(availability(:en)).to have_attributes(state: "open_to_offers", text: "Open to offers", open_to_work?: false)
      expect(availability(:pl)).to have_attributes(state: "open_to_offers", text: "Rozważam nowe oferty")
    end

    it "shows the current Role and its company when the Owner is employed" do
      profile.update_column(:availability, "employed")

      expect(availability(:en)).to have_attributes(state: "employed", text: "Lead @ Analytical Engines")
      expect(availability(:pl)).to have_attributes(state: "employed", text: "Lead @ Analytical Engines")
    end

    it "says open to offers when the Owner is employed but the current Role has ended" do
      profile.update_column(:availability, "employed")
      current_role.update!(end_on: "2026-11")

      expect(availability(:en)).to have_attributes(state: "open_to_offers", text: "Open to offers")
      expect(availability(:pl)).to have_attributes(state: "open_to_offers", text: "Rozważam nowe oferty")
    end
  end

  describe "the Updated date" do
    it "is the last change to any section" do
      expect(cv.updated_on).to eq(Date.new(2026, 1, 10))
    end

    it "is the day the CV was first published while no section has content" do
      Experience.destroy_all

      expect(described_class.new(profile: build(:profile)).updated_on).to eq(Date.new(2026, 12, 5))
      expect(cv.created_on).to eq(Date.new(2026, 12, 5))
    end

    it "moves when Education changes" do
      travel_to(Time.zone.parse("2026-04-07 12:00")) { create(:education) }

      expect(cv.updated_on).to eq(Date.new(2026, 4, 7))
    end

    it "moves when a Language changes" do
      travel_to(Time.zone.parse("2026-04-07 12:00")) { create(:language) }

      expect(cv.updated_on).to eq(Date.new(2026, 4, 7))
    end

    it "moves when a Link changes" do
      travel_to Time.zone.parse("2026-03-05 12:00") do
        profile.links.first.update!(display: "blog")
      end

      expect(described_class.new(profile: profile.reload).updated_on).to eq(Date.new(2026, 3, 5))
    end

    it "moves when an Experience, a Role or a bullet changes" do
      travel_to(Time.zone.parse("2026-04-07 12:00")) { experience.bullets.first.update!(text_pl: "Zbudowałem silnik.") }
      expect(cv.updated_on).to eq(Date.new(2026, 4, 7))

      travel_to(Time.zone.parse("2026-05-08 12:00")) { current_role.destroy! }
      expect(described_class.new(profile:).updated_on).to eq(Date.new(2026, 5, 8))
    end

    it "moves forward, not back, when the Experience changed last is deleted" do
      profile
      travel_to(Time.zone.parse("2026-04-07 12:00")) { experience.update!(location_en: "Copenhagen") }
      travel_to(Time.zone.parse("2026-04-09 12:00")) { experience.reload.destroy! }

      expect(described_class.new(profile: profile.reload).updated_on).to eq(Date.new(2026, 4, 9))
    end

    it "moves when a skill group or a Skill changes" do
      group = travel_to(Time.zone.parse("2026-04-07 12:00")) { create(:skill_group) }
      expect(cv.updated_on).to eq(Date.new(2026, 4, 7))

      travel_to(Time.zone.parse("2026-05-08 12:00")) { group.skills.first.update!(name_en: "Postgres") }
      expect(described_class.new(profile:).updated_on).to eq(Date.new(2026, 5, 8))
    end

    it "moves forward, not back, when the last skill group is deleted" do
      profile
      group = travel_to(Time.zone.parse("2026-04-07 12:00")) { create(:skill_group) }
      travel_to(Time.zone.parse("2026-04-09 12:00")) { group.destroy! }

      expect(described_class.new(profile: profile.reload).updated_on).to eq(Date.new(2026, 4, 9))
    end

    it "moves forward, not back, when the last Education entry is deleted" do
      profile
      entry = travel_to(Time.zone.parse("2026-04-07 12:00")) { create(:education) }
      travel_to(Time.zone.parse("2026-04-09 12:00")) { entry.destroy! }

      expect(described_class.new(profile: profile.reload).updated_on).to eq(Date.new(2026, 4, 9))
    end

    it "moves when a Project or a stack item changes" do
      project = travel_to(Time.zone.parse("2026-04-07 12:00")) { create(:project) }
      expect(cv.updated_on).to eq(Date.new(2026, 4, 7))

      travel_to(Time.zone.parse("2026-05-08 12:00")) { create(:stack_item, project:) }
      expect(described_class.new(profile:).updated_on).to eq(Date.new(2026, 5, 8))
    end

    it "moves forward, not back, when the last Project is deleted" do
      profile
      project = travel_to(Time.zone.parse("2026-04-07 12:00")) { create(:project) }
      travel_to(Time.zone.parse("2026-04-09 12:00")) { project.destroy! }

      expect(described_class.new(profile: profile.reload).updated_on).to eq(Date.new(2026, 4, 9))
    end

    it "moves forward, not back, when the last Language is deleted" do
      profile
      language = travel_to(Time.zone.parse("2026-04-07 12:00")) { create(:language) }
      travel_to(Time.zone.parse("2026-04-09 12:00")) { language.destroy! }

      expect(described_class.new(profile: profile.reload).updated_on).to eq(Date.new(2026, 4, 9))
    end
  end

  it "turns role dates into months, with no end date for the current role" do
    current, earlier = cv.experiences.first.roles

    expect(current.start_on).to eq(Date.new(2020, 3, 1))
    expect(current).to be_current
    expect(earlier.end_on).to eq(Date.new(2020, 3, 1))
    expect(earlier).not_to be_current
  end

  it "knows the current role and where it is held, and none once it has ended" do
    expect(cv.current_role.title).to eq("Lead")
    expect(cv.current_experience.company).to eq("Analytical Engines")
    expect(cv.current_job).to eq("Lead @ Analytical Engines")

    current_role.update!(end_on: "2024-01")
    ended = described_class.new(profile:)
    expect(ended.current_role).to be_nil
    expect(ended.current_experience).to be_nil
    expect(ended.current_job).to be_nil
  end

  it "takes the newest current Role when several Experiences have one" do
    side = create(:experience, company: "Side Gig")
    create(:role, experience: side, title: "Founder", start_on: Date.new(2024, 1), end_on: nil)

    expect(cv.current_job).to eq("Founder @ Side Gig")
  end

  it "finds the current Role even when a later one has ended" do
    current_role.update!(start_on: "2017-01")

    expect(cv.experiences.first.roles.map(&:title)).to eq(%w[Engineer Lead])
    expect(cv.current_job).to eq("Lead @ Analytical Engines")
  end

  it "lists the Experiences newest first and leaves out those without Roles" do
    create(:experience, company: "Draft")
    older = create(:experience, company: "Babbage & Co", location_en: "London", location_pl: "Londyn")
    create(:role, experience: older, start_on: Date.new(2015, 1), end_on: Date.new(2017, 12))

    expect(cv.experiences.map(&:company)).to eq([ "Analytical Engines", "Babbage & Co" ])
    I18n.with_locale(:pl) { expect(cv.experiences.last.location).to eq("Londyn") }
  end

  it "reads the Projects from their records, in the Owner's order and the current locale, with an optional link, context and stack" do
    notes = create(:project, name_en: "Notes", context_en: "Internal", description_en: "Annotates.", position: 2)
    engine = create(:project, name_en: "Engine", name_pl: "Silnik", url: "https://example.com/engine", position: 1)
    create(:stack_item, project: engine, name: "Go", position: 2)
    create(:stack_item, project: engine, name: "Ruby", position: 1)

    expect(cv.projects).to eq([
      described_class::Project.new(id: engine.id, name: "Engine", context: nil, description: "Computes tables.", stack: %w[Ruby Go],
        url: "https://example.com/engine", highlighted: false),
      described_class::Project.new(id: notes.id, name: "Notes", context: "Internal", description: "Annotates.", stack: [], url: nil)
    ])
    I18n.with_locale(:pl) do
      expect(cv.projects.map(&:name)).to eq(%w[Silnik Notes])
      expect(cv.projects.last.description).to eq("Annotates.")
    end
  end

  it "names the sections that have content, in CV order" do
    create(:project)
    expect(cv.sections).to eq(%w[summary experience projects])

    Experience.destroy_all
    expect(described_class.new(profile:).sections).to eq(%w[summary projects])
  end

  it "reads Education from its records, newest first, in the current locale" do
    create(:education, degree_en: "BSc", school_en: "King's College", school_pl: "Kolegium Królewskie", start_year: 2001, end_year: 2004)
    create(:education, degree_en: "MSc", degree_pl: "Magister", school_en: "UCL", start_year: 2004, end_year: 2006)

    expect(cv.education).to eq([
      described_class::Education.new(degree: "MSc", school: "UCL", start_year: 2004, end_year: 2006),
      described_class::Education.new(degree: "BSc", school: "King's College", start_year: 2001, end_year: 2004)
    ])
    I18n.with_locale(:pl) { expect(cv.education.map { [ _1.degree, _1.school ] }).to eq([ %w[Magister UCL], [ "BSc", "Kolegium Królewskie" ] ]) }
  end

  it "reads the skill groups and their Skills as lists in the Owner's order, in the current locale" do
    data = create(:skill_group, name_en: "Data", name_pl: "Dane", position: 2)
    dbt = create(:skill, skill_group: data, name_en: "dbt", position: 1)
    architecture = create(:skill_group, name_en: "Architecture", position: 1,
      skills: [ build(:skill, skill_group: nil, name_en: "microservices", name_pl: "mikroserwisy", position: 0) ])
    skill = ->(record, name) { described_class::Skill.new(id: record.id, name:, highlighted: false) }

    expect(cv.skill_groups).to eq([
      described_class::SkillGroup.new(name: "Architecture", skills: [ skill.(architecture.skills.first, "microservices") ]),
      described_class::SkillGroup.new(name: "Data", skills: [ skill.(data.skills.first, "PostgreSQL"), skill.(dbt, "dbt") ])
    ])
    I18n.with_locale(:pl) do
      expect(cv.skill_groups.map { [ _1.name, _1.skills.map(&:name) ] }).to eq([ [ "Architecture", [ "mikroserwisy" ] ], [ "Dane", [ "PostgreSQL", "dbt" ] ] ])
    end
  end

  it "reads the Languages from their records, in the Owner's order, with the level's wording in the current locale" do
    create(:language, name_en: "Ukrainian", name_pl: "ukraiński", level: "native", position: 1)
    create(:language, name_en: "English", level: "c1", position: 0)

    expect(cv.languages).to eq([
      described_class::Language.new(name: "English", level: "C1"),
      described_class::Language.new(name: "Ukrainian", level: "native")
    ])
    I18n.with_locale(:pl) do
      expect(cv.languages.map { [ _1.name, _1.level ] }).to eq([ %w[English C1], %w[ukraiński ojczysty] ])
    end
  end

  it "reads each section once per locale" do
    readers = %i[profile skill_groups experiences education languages projects sections]

    english = readers.map { cv.public_send(_1) }

    readers.zip(english).each { |reader, value| expect(cv.public_send(reader)).to equal(value) }
    expect(cv.updated_on).to equal(cv.updated_on)
    I18n.with_locale(:pl) { expect(cv.profile).not_to equal(english.first) }
  end

  it "returns empty lists for sections the content leaves out" do
    expect(cv.skill_groups).to eq([])
    expect(cv.projects).to eq([])
    expect(cv.education).to eq([])
    expect(cv.languages).to eq([])
  end

  describe "the real content in db/seeds/cv.yml" do
    subject(:cv) { described_class.load }

    before { BaseCv::Import.call }

    it "loads in both languages with every section filled" do
      %i[en pl].each do |locale|
        I18n.with_locale(locale) do
          expect(cv.profile.name).to eq("Valerii Shchetko")
          expect([ cv.profile.headline, cv.summary, cv.meta_description ]).to all(be_present)
          expect(cv.meta_description.length).to be <= 160 # longer gets cut off in search results
          expect(cv.skill_groups).to all(have_attributes(name: be_present, skills: all(be_present)))
          expect(cv.skill_groups.flat_map(&:skills).size).to eq(42)
          expect(cv.experiences).to all(have_attributes(company: be_present, roles: be_present))
          expect(cv.projects).to all(have_attributes(name: be_present, description: be_present, stack: all(be_present)))
          expect(cv.projects.flat_map(&:stack).size).to eq(21)
          expect(cv.education).to be_present
          expect(cv.languages).to all(have_attributes(name: be_present, level: be_present))
        end
      end
    end
  end
end
