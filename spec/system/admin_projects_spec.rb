require "rails_helper"

RSpec.describe "Editing Projects in the Admin area", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  def projects = all("form > div > [data-nested-rows-target=list] > .admin-row")
  def project(name) = projects.find { _1.find_field("Name (EN)").value == name }
  def stack_in(row) = row.all(".admin-stack-item").map { _1.find_field("Stack item").value }

  def cv_projects
    all("section[aria-labelledby=projects] article").map { |card| [ card.find("h3").text.squish, card.all(".cv-chip").map(&:text) ] }
  end

  before do
    create(:user)
    csp_violations
    visit "/admin/projects"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "Projects")
  end

  it "adds, edits, removes and reorders Projects and stack items in one save, and the CV shows them" do
    within(project("shchetkov.dev")) do
      click_button "Move Project down"
      within(all(".admin-stack-item")[1]) { click_button "Move stack item up" }
      within(all(".admin-stack-item").last) { click_button "Remove stack item" }
      click_button "Add stack item"
      within(all(".admin-stack-item").last) { fill_in "Stack item", with: "Turbo" }
    end
    within(project("Multi-agent development setup")) { click_button "Remove Project" }
    click_button "Add Project"
    within(projects.last) do
      fill_in "Name (EN)", with: "Chess bot"
      fill_in "Context (PL)", with: "Hobby"
      fill_in "Context (EN)", with: "Hobby"
      fill_in "Description (EN)", with: "Plays chess."
      fill_in "Description (PL)", with: "Gra w szachy."
      fill_in "URL", with: "https://github.com/vschetko/chess"
      click_button "Add stack item"
      fill_in "Stack item", with: "Go"
      click_button "Move Project up"
    end
    click_button "Save"

    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(page).to have_current_path("/admin/projects")
    expect(projects.map { _1.find_field("Name (EN)").value })
      .to eq([ "shipIT", "shchetkov.dev", "Chess bot", "Ticket preparation agent" ])
    expect(stack_in(project("shchetkov.dev"))).to eq([ "Hotwire", "Ruby on Rails 8", "SQLite", "RSpec", "Kamal", "Turbo" ])

    visit "/pl"
    expect(cv_projects.map(&:first)).to eq([
      "shipIT · W trakcie tworzenia, wkrótce", "shchetkov.dev", "Chess bot · Hobby",
      "Agent do przygotowania ticketów · Narzędzie wewnętrzne w AirHelp"
    ])
    expect(cv_projects[2]).to eq([ "Chess bot · Hobby", [ "Go" ] ])
    expect(page).to have_css("a.cv-project-repo[href='https://github.com/vschetko/chess']")
    expect(csp_violations).to be_empty
  end

  it "won't save a Project with a URL other than http(s), and keeps the form as it was" do
    within(project("shipIT")) do
      fill_in "URL", with: "ftp://example.com/shipit"
      click_button "Remove stack item", match: :first
    end
    click_button "Save"

    expect(page).to have_css("[role=alert]", text: "Project 2: URL is invalid")
    expect(project("shipIT").find_field("URL").value).to eq("ftp://example.com/shipit")
    expect(stack_in(project("shipIT")).size).to eq(5)
    expect(Project.find_by!(name_en: "shipIT")).to have_attributes(url: nil, stack_items: have_attributes(size: 6))
  end
end
