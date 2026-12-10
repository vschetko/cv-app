require "rails_helper"

RSpec.describe BaseCv::Import do
  let(:yaml) { YAML.safe_load_file(BaseCv::Import::SEED_PATH) }

  it "copies the Profile and its Links from db/seeds/cv.yml when there is none" do
    expect(described_class.call).to include("Profile")

    profile = Profile.instance
    data = yaml.fetch("profile")
    expect(profile).to have_attributes(
      first_name: data["first_name"], last_name: data["last_name"], email: data["email"],
      availability: data["availability"], headline_en: data["headline_en"], summary_pl: data["summary_pl"],
      meta_description_en: data["meta_description_en"]
    )
    expect(profile.links.map { |link| link.slice(:label, :url, :display, :icon) })
      .to eq(data["links"].map { |link| link.slice("label", "url", "display", "icon") })
    expect(profile.links.map(&:position)).to eq((0...data["links"].size).to_a)
  end

  it "copies the Experiences with their Roles and bullets, pairing English and Polish bullets by position" do
    expect(described_class.call).to include("Experience")

    data = yaml.fetch("experiences")
    experiences = Experience.newest_first.includes(:roles, :bullets)
    expect(experiences.map(&:company)).to eq(data.map { _1["company"] })
    experiences.zip(data).each do |experience, source|
      expect(experience).to have_attributes(location_en: source["location_en"], location_pl: source["location_pl"])
      expect(experience.roles.map { [ _1.title, _1.start_on.strftime("%Y-%m"), _1.end_on&.strftime("%Y-%m") ] })
        .to eq(source["roles"].map { [ _1["title"], _1["start"].to_s, _1["end"]&.to_s ] })
      expect(experience.bullets.map { [ _1.text_en, _1.text_pl ] }).to eq(source["bullets_en"].zip(source["bullets_pl"]))
      expect(experience.bullets.map(&:position)).to eq((0...source["bullets_en"].size).to_a)
    end
  end

  it "copies Education from db/seeds/cv.yml when there is none" do
    expect(described_class.call).to include("Education")

    expect(Education.order(:id).map { |entry| entry.slice(:degree_en, :degree_pl, :school_en, :school_pl, :start_year, :end_year) })
      .to eq(yaml.fetch("education").map { |entry|
        { **entry.slice("degree_en", "degree_pl", "school_en", "school_pl"), "start_year" => entry["start"], "end_year" => entry["end"] }
      })
  end

  it "copies the skill groups, splitting each into Skills at the commas outside brackets" do
    expect(described_class.call).to include("Skills")

    data = yaml.fetch("skills")
    groups = SkillGroup.ordered.includes(:skills)
    expect(groups.map { [ _1.name_en, _1.name_pl, _1.position ] })
      .to eq(data.each_with_index.map { |group, position| [ group["group_en"], group["group_pl"], position ] })
    expect(groups.map { |group| group.skills.map(&:name_en).join(", ") })
      .to eq(data.map { _1["items_en"].squish })
    expect(Skill.count).to eq(42)
    expect(groups.first.skills.map(&:name_en)).to include("Go (Gin, gRPC)")
    groups.each { |group| expect(group.skills.map(&:position)).to eq((0...group.skills.size).to_a) }
  end

  it "pairs Polish Skills with English ones by position, leaving Polish blank where it is missing or the same" do
    described_class.call

    expect(SkillGroup.ordered.includes(:skills).to_h { [ _1.name_en, _1.skills.map(&:name_pl).compact ] }).to eq(
      "Languages & frameworks" => [],
      "Architecture & APIs" => [ "mikroserwisy", "architektura sterowana zdarzeniami (event-driven)" ],
      "Data" => [],
      "Cloud & DevOps" => [],
      "AI & practices" => [
        "agenci AI do programowania (Claude Code, GitHub Copilot, OpenCode)", "workflowy agentowe (agentic workflows)",
        "zasady SOLID", "dyżury on-call i obsługa incydentów"
      ]
    )
    expect(Skill.find_by!(name_en: "microservices").name_pl).to eq("mikroserwisy")
    expect(Skill.find_by!(name_en: "REST").name_pl).to be_nil
  end

  it "copies the Languages from db/seeds/cv.yml, in the file's order, when there are none" do
    expect(described_class.call).to include("Languages")

    expect(Language.ordered.map { |language| language.slice(:name_en, :name_pl, :level, :position) })
      .to eq(yaml.fetch("languages").each_with_index.map { |entry, position| { **entry.slice("name_en", "name_pl", "level"), "position" => position } })
  end

  it "copies the Projects in the file's order, splitting each stack into items at the commas outside brackets" do
    expect(described_class.call).to include("Projects")

    data = yaml.fetch("projects")
    projects = Project.ordered.includes(:stack_items)
    fields = %w[name_en name_pl context_en context_pl description_en description_pl url]
    expect(projects.map { |project| project.slice(*fields, "position") })
      .to eq(data.each_with_index.map { |entry, position| { **fields.index_with { entry[_1] }, "position" => position } })
    expect(projects.map { |project| project.stack_items.map(&:name).join(", ") }).to eq(data.map { _1["stack"] })
    expect(projects.first.stack_items.map(&:name)).to eq([ "Ruby on Rails 8", "Hotwire", "SQLite", "RSpec", "Kamal", "GitHub Actions" ])
    projects.each { |project| expect(project.stack_items.map(&:position)).to eq((0...project.stack_items.size).to_a) }
  end

  it "keeps the file's date as the imported rows' change time" do
    described_class.call

    changed_at = Time.zone.parse(yaml.fetch("updated"))
    expect(Profile.instance).to have_attributes(created_at: changed_at, updated_at: changed_at)
    [ Link, Experience, Role, Bullet, Education, SkillGroup, Skill, Language, Project, StackItem ].each do |model|
      expect(model.pluck(:created_at, :updated_at).flatten.uniq).to eq([ changed_at ])
    end
  end

  it "changes nothing when run again" do
    described_class.call

    expect { expect(described_class.call).to eq([]) }
      .not_to(change { [ Profile, Link, Experience, Role, Bullet, Education, SkillGroup, Skill, Language, Project, StackItem ].map { _1.pluck(:id, :updated_at) } })
  end

  it "doesn't bring back Experiences the Owner deleted" do
    described_class.call
    Experience.destroy_all

    expect(described_class.call).to eq([])
    expect(Experience.count).to eq(0)
  end

  it "doesn't bring back Skills the Owner deleted" do
    described_class.call
    SkillGroup.destroy_all

    expect(described_class.call).to eq([])
    expect(Skill.count).to eq(0)
  end

  it "doesn't bring back Education the Owner deleted" do
    described_class.call
    Education.destroy_all

    expect(described_class.call).to eq([])
    expect(Education.count).to eq(0)
  end

  context "when the Profile in the file is Employed" do
    before do
      yaml["profile"]["availability"] = "employed"
      yaml["experiences"].first["roles"].first.delete("end")
      allow(YAML).to receive(:safe_load_file).and_return(yaml)
    end

    it "imports it, as the file's current Role is imported first" do
      expect(described_class.call).to contain_exactly("Profile", "Experience", "Education", "Skills", "Languages", "Projects")
      expect(Profile.instance).to be_employed
    end
  end

  it "never adds to Experiences the Owner already has" do
    create(:experience, company: "Edited")

    expect(described_class.call).to eq(%w[Profile Education Skills Languages Projects])
    expect(Experience.pluck(:company)).to eq([ "Edited" ])
  end

  context "when an Experience has different numbers of English and Polish bullets" do
    before do
      yaml["experiences"].second["bullets_pl"].pop
      allow(YAML).to receive(:safe_load_file).and_return(yaml)
    end

    it "stops with an error naming the company, and imports nothing" do
      company = yaml["experiences"].second["company"]

      expect { described_class.call }
        .to raise_error(described_class::Error, /\AExperience at #{Regexp.escape(company)} has \d+ English and \d+ Polish bullets/)
      expect([ Profile, Experience, Role, Bullet, Education, Language ].map(&:count)).to all(eq(0))
    end
  end

  context "when a skill group has different numbers of English and Polish Skills" do
    before do
      yaml["skills"].last["items_pl"] += ", jeszcze jedna"
      allow(YAML).to receive(:safe_load_file).and_return(yaml)
    end

    it "stops with an error naming the group, and imports nothing" do
      expect { described_class.call }
        .to raise_error(described_class::Error, /\ASkill group AI & practices has 7 English and 8 Polish Skills/)
      expect([ Profile, Experience, Education, SkillGroup, Skill, BaseCv::ImportedSection ].map(&:count)).to all(eq(0))
    end
  end

  it "never adds to Skills the Owner already has" do
    create(:skill_group, name_en: "Edited")

    expect(described_class.call).not_to include("Skills")
    expect(SkillGroup.pluck(:name_en)).to eq([ "Edited" ])
  end

  it "never adds to Education the Owner has edited" do
    create(:education, degree_en: "Edited")

    expect(described_class.call).not_to include("Education")
    expect(Education.pluck(:degree_en)).to eq([ "Edited" ])
  end

  it "doesn't bring back Languages the Owner deleted" do
    described_class.call
    Language.destroy_all

    expect(described_class.call).to eq([])
    expect(Language.count).to eq(0)
  end

  it "doesn't bring back Projects the Owner deleted" do
    described_class.call
    Project.destroy_all

    expect(described_class.call).to eq([])
    expect(StackItem.count).to eq(0)
  end

  it "never adds to Projects the Owner has edited" do
    create(:project, name_en: "Edited")

    expect(described_class.call).not_to include("Projects")
    expect(Project.pluck(:name_en)).to eq([ "Edited" ])
  end

  it "never adds to Languages the Owner has edited" do
    create(:language, name_en: "Edited")

    expect(described_class.call).not_to include("Languages")
    expect(Language.pluck(:name_en)).to eq([ "Edited" ])
  end

  context "when a Language in the file has a level outside the list" do
    before do
      yaml["languages"].second["level"] = "fluent"
      allow(YAML).to receive(:safe_load_file).and_return(yaml)
    end

    it "stops with an error naming the Language, and imports nothing" do
      name = yaml["languages"].second["name_en"]

      expect { described_class.call }
        .to raise_error(described_class::Error, "Language #{name} has the level \"fluent\"; it must be one of a1, a2, b1, b2, c1, c2, native")
      expect([ Profile, Experience, Education, Language, BaseCv::ImportedSection ].map(&:count)).to all(eq(0))
    end
  end

  it "never overwrites a Profile the Owner has edited" do
    create(:profile, first_name: "Edited")

    described_class.call

    expect(Profile.instance.first_name).to eq("Edited")
    expect(Link.count).to eq(0)
  end
end
