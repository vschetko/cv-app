require "rails_helper"

RSpec.describe "Editing Skills in the Admin area", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  def groups = all("form > div > [data-nested-rows-target=list] > .admin-row")
  def group(name) = groups.find { _1.find_field("Group name (EN)").value == name }
  def skills_in(row) = row.all(".admin-skill").map { _1.find_field("Skill (EN)").value }

  def cv_skills
    all(".cv-skills > div").map { |group| [ group.find("dt").text, group.all(".cv-chip").map(&:text) ] }
  end

  before do
    create(:user)
    csp_violations
    visit "/admin/skills"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "Skills")
  end

  it "adds, edits, removes and reorders groups and Skills in one save, and the CV shows them" do
    within(group("Data")) do
      click_button "Move group up"
      within(all(".admin-skill")[1]) { click_button "Move Skill up" }
      within(all(".admin-skill").last) { click_button "Remove Skill" }
      click_button "Add Skill"
      within(all(".admin-skill").last) do
        fill_in "Skill (EN)", with: "SQLite"
      end
    end
    within(group("Cloud & DevOps")) { click_button "Remove group" }
    click_button "Add group"
    within(groups.last) do
      fill_in "Group name (EN)", with: "Hobbies"
      fill_in "Group name (PL)", with: "Hobby"
      fill_in "Skill (EN)", with: "Chess"
      fill_in "Skill (PL)", with: "Szachy"
      click_button "Add Skill"
      within(all(".admin-skill").last) { fill_in "Skill (EN)", with: "Dropped before saving" }
      within(all(".admin-skill").last) { click_button "Remove Skill" }
      click_button "Move group up"
    end
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(page).to have_current_path("/admin/skills")
    expect(groups.map { _1.find_field("Group name (EN)").value })
      .to eq([ "Languages & frameworks", "Data", "Architecture & APIs", "Hobbies", "AI & practices" ])
    expect(skills_in(group("Data"))).to eq(%w[MySQL PostgreSQL Redis DynamoDB Elasticsearch ClickHouse BigQuery Snowflake SQLite])

    visit "/pl"
    expect(cv_skills.map(&:first)).to eq([ "Języki i frameworki", "Dane", "Architektura i API", "Hobby", "AI i praktyki" ])
    expect(cv_skills[3]).to eq([ "Hobby", [ "Szachy" ] ])
    expect(csp_violations).to be_empty
  end

  it "won't save a group without Skills, and keeps the form as it was" do
    within(group("Data")) do
      all(".admin-skill").size.times { within(first(".admin-skill")) { click_button "Remove Skill" } }
    end
    click_button "Save"

    expect(page).to have_css("[role=alert]", text: "Skill group 3: Add at least one Skill, or remove the group")
    expect(SkillGroup.find_by!(name_en: "Data").skills.count).to eq(9)
  end

  it "still saves after a failed save that came back with a removed group holding a blank Skill" do
    within(group("Data")) do
      click_button "Add Skill"
      click_button "Remove group"
    end
    within(group("Cloud & DevOps")) do
      all(".admin-skill").size.times { within(first(".admin-skill")) { click_button "Remove Skill" } }
    end
    click_button "Save"
    expect(page).to have_css("[role=alert]", text: "Add at least one Skill")

    within(group("Cloud & DevOps")) do
      click_button "Add Skill"
      fill_in "Skill (EN)", with: "Docker"
    end
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(SkillGroup.pluck(:name_en)).to include("Cloud & DevOps")
    expect(SkillGroup.pluck(:name_en)).not_to include("Data")
    expect(SkillGroup.find_by!(name_en: "Cloud & DevOps").skills.pluck(:name_en)).to eq([ "Docker" ])
  end
end
