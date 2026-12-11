require "rails_helper"

RSpec.describe "Admin Skills page", type: :request do
  let!(:owner) { create(:user) }
  let(:groups) { SkillGroup.ordered.includes(:skills).to_a }
  let(:data) { groups.find { _1.name_en == "Data" } }

  def page = Capybara.string(response.body)

  def sign_in
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }
  end

  def update(rows) = patch "/admin/skills", params: { skill_group: { skill_groups_attributes: rows } }

  def kept(group, position = group.position) = { id: group.id, position: position.to_s, _destroy: "0" }

  def cv_skills
    get "/"
    page.all(".cv-skills > div").map { |group| [ group.find("dt").text, group.all(".cv-chip").map(&:text) ] }
  end

  it "needs a signed-in Owner" do
    get "/admin/skills"
    expect(response).to redirect_to("/admin/session/new")

    update("0" => { id: data.id, _destroy: "1" })
    expect(response).to redirect_to("/admin/session/new")
    expect(SkillGroup.count).to eq(5)
  end

  context "when signed in" do
    before { sign_in }

    it "shows each group with its Skills, English and Polish side by side, in the Owner's order" do
      get "/admin/skills"

      expect(response).to have_http_status(:ok)
      expect(page.all("form > div > [data-nested-rows-target=list] > fieldset > .admin-pair input[name$='[name_en]']").map(&:value))
        .to eq(groups.map(&:name_en))
      expect(page).to have_field("Group name (PL)", with: "Dane")
      expect(page).to have_field("Skill (EN)", with: "microservices")
      expect(page).to have_field("Skill (PL)", with: "mikroserwisy")
      expect(page).to have_field("Skill (EN)", count: 42)
      expect(page).to have_css("template", visible: :all, count: 6)
      expect(page.all("nav a").map(&:text)).to eq([ "Admin area", "Profile", "Skills", "Experience", "Education", "Languages", "Projects", "Revisions", "Variants" ])
      expect(page).to have_css("nav a[aria-current=page]", text: "Skills")
    end

    it "renames, adds, removes and reorders groups and Skills in one save" do
      skills = data.skills
      others = groups - [ data ]
      update(
        "0" => { **kept(data, 0), name_en: "Databases", skills_attributes: {
          "0" => { id: skills.first.id, position: "1", name_en: "Postgres", _destroy: "0" },
          "1" => { id: skills.second.id, position: "0", _destroy: "0" },
          "2" => { id: skills.third.id, _destroy: "1" },
          "3" => { name_en: "SQLite", name_pl: "", position: "9", _destroy: "0" }
        } },
        **others.each_with_index.to_h { |group, index| [ (index + 1).to_s, kept(group, index + 1) ] },
        "9" => { name_en: "Hobbies", name_pl: "Hobby", position: "9", _destroy: "0",
                 skills_attributes: { "0" => { name_en: "Chess", position: "0", _destroy: "0" } } }
      )

      expect(response).to redirect_to("/admin/skills")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Saved")

      shown = cv_skills
      expect(shown.first).to eq([ "Databases", [ "MySQL", "Postgres", "DynamoDB", "Elasticsearch", "ClickHouse", "BigQuery", "Snowflake", "dbt", "SQLite" ] ])
      expect(shown.map(&:first)).to eq([ "Databases", *others.map(&:name_en), "Hobbies" ])
      expect(shown.last).to eq([ "Hobbies", [ "Chess" ] ])

      get "/pl"
      expect(page).to have_css(".cv-skills dt", text: "Hobby")
    end

    it "removes a whole group with its Skills" do
      update("0" => { id: data.id, _destroy: "1" })

      expect(response).to redirect_to("/admin/skills")
      expect(SkillGroup.where(id: data.id)).to be_none
      expect(Skill.count).to eq(42 - 9)
      expect(cv_skills.map(&:first)).not_to include("Data")
    end

    it "hides the section on the CV once every group is removed" do
      update(groups.each_with_index.to_h { |group, index| [ index.to_s, { id: group.id, _destroy: "1" } ] })

      expect(SkillGroup.count).to eq(0)
      get "/"
      expect(page).to have_no_css("section[aria-labelledby=skills]")
      expect(page).to have_no_css(".cv-nav a[href='#skills']")
    end

    it "re-renders the CV PDF after a save, but not after a failed one" do
      expect { update(groups.to_h { [ _1.id.to_s, kept(_1).merge(name_en: "#{_1.name_en}!") ] }) }.to have_enqueued_job(CvPdfJob)
      expect { update("0" => { name_en: "", position: "9", _destroy: "0" }) }.not_to have_enqueued_job(CvPdfJob)
    end

    it "saves an empty section without parameters" do
      SkillGroup.destroy_all

      patch "/admin/skills"

      expect(response).to redirect_to("/admin/skills")
    end

    it "keeps every row with the errors when one is invalid, and saves nothing" do
      update(
        "0" => { **kept(data), name_en: "Renamed", skills_attributes: data.skills.to_h { [ _1.id.to_s, { id: _1.id, _destroy: "1" } ] } },
        "1" => { name_en: "", position: "9", _destroy: "0", skills_attributes: { "0" => { name_en: "", position: "0" } } },
        "2" => { name_en: "Unsaved", position: "10", _destroy: "0", skills_attributes: { "0" => { name_en: "Kept", position: "0" } } }
      )

      expect(response).to have_http_status(:unprocessable_content)
      alert = page.find("[role=alert]")
      expect(alert).to have_text("Skill group #{data.position + 1}: Add at least one Skill, or remove the group")
      expect(alert).to have_text("Skill group 6: Group name (EN) can't be blank")
      expect(alert).to have_text("Skill group 6: Skill (EN) can't be blank")
      expect(page).to have_field("Group name (EN)", with: "Renamed")
      expect(page).to have_field("Skill (EN)", with: "Kept")
      expect(page).to have_css("[data-nested-rows-target=list] > fieldset[hidden] input[name$='[_destroy]'][value='1']", visible: :all, count: 9)
      expect(page).to have_css("form > div > [data-nested-rows-target=list] > .admin-row", count: 7)
      expect(data.reload.name_en).to eq("Data")
      expect(Skill.count).to eq(42)
    end

    it "refuses a group or a Skill from elsewhere" do
      update("0" => { id: 0, name_en: "Forged" })
      expect(response).to have_http_status(:not_found)

      other = groups.find { _1.name_en == "Cloud & DevOps" }
      update("0" => { **kept(data), skills_attributes: { "0" => { id: other.skills.first.id, name_en: "Moved" } } })
      expect(response).to have_http_status(:not_found)
      expect(other.skills.first.reload.name_en).not_to eq("Moved")
    end

    it "ignores fields it doesn't know" do
      skill = data.skills.first
      update("0" => { **kept(data), created_at: "2000-01-01", skills_attributes: { "0" => { id: skill.id, skill_group_id: 0, created_at: "2000-01-01", name_en: "Changed" } } })

      expect(skill.reload).to have_attributes(name_en: "Changed", skill_group_id: data.id)
      expect([ skill.created_at.year, data.reload.created_at.year ]).not_to include(2000)
    end
  end
end
