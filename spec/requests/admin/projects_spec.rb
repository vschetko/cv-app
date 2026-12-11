require "rails_helper"

RSpec.describe "Admin Projects page", type: :request do
  let!(:owner) { create(:user) }
  let(:projects) { Project.ordered.includes(:stack_items).to_a }
  let(:site) { projects.find { _1.name_en == "shchetkov.dev" } }
  let(:game) { projects.find { _1.name_en == "shipIT" } }

  def page = Capybara.string(response.body)

  def sign_in
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }
  end

  def update(rows) = patch "/admin/projects", params: { project: { projects_attributes: rows } }

  def kept(project, position = project.position) = { id: project.id, position: position.to_s, _destroy: "0" }

  def cv_projects(path = "/")
    get path
    page.all("section[aria-labelledby=projects] article").map do |card|
      [ card.find("h3").text.squish, card.all(".cv-chip").map(&:text) ]
    end
  end

  it "needs a signed-in Owner" do
    get "/admin/projects"
    expect(response).to redirect_to("/admin/session/new")

    update("0" => { id: site.id, _destroy: "1" })
    expect(response).to redirect_to("/admin/session/new")
    expect(Project.count).to eq(4)
  end

  context "when signed in" do
    before { sign_in }

    it "shows each Project with its stack, English and Polish side by side, in the Owner's order" do
      get "/admin/projects"

      expect(response).to have_http_status(:ok)
      expect(page.all("form > div > [data-nested-rows-target=list] > fieldset > .admin-pair input[name$='[name_en]']").map(&:value))
        .to eq(projects.map(&:name_en))
      expect(page).to have_field("Name (PL)", with: "Agent do przygotowania ticketów")
      expect(page).to have_field("Context (PL)", with: "W trakcie tworzenia, wkrótce")
      expect(page).to have_field("Description (EN)", with: site.description_en)
      expect(page).to have_field("URL", with: "https://github.com/vschetko/cv-app")
      expect(page).to have_field("Stack item", with: "Hotwire")
      expect(page).to have_field("Stack item", count: 21)
      expect(page).to have_css("template", visible: :all, count: 5)
      expect(page.all("nav a").map(&:text)).to eq([ "Admin area", "Profile", "Skills", "Experience", "Education", "Languages", "Projects", "Revisions", "Variants" ])
      expect(page).to have_css("nav a[aria-current=page]", text: "Projects")
    end

    it "edits, adds, removes and reorders Projects and stack items in one save" do
      items = site.stack_items
      others = projects - [ site, game ]
      update(
        "0" => { **kept(site, 3), name_en: "This site", context_pl: "Ta strona", url: "", stack_items_attributes: {
          "0" => { id: items.first.id, position: "1", name: "Rails 8", _destroy: "0" },
          "1" => { id: items.second.id, position: "0", _destroy: "0" },
          "2" => { id: items.third.id, _destroy: "1" },
          "3" => { name: "Turbo", position: "9", _destroy: "0" }
        } },
        "1" => { id: game.id, _destroy: "1" },
        **others.each_with_index.to_h { |project, index| [ (index + 2).to_s, kept(project, index) ] },
        "9" => { name_en: "Chess bot", description_en: "Plays chess.", description_pl: "Gra w szachy.", position: "2", _destroy: "0" }
      )

      expect(response).to redirect_to("/admin/projects")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Saved")

      expect(cv_projects).to eq([
        *others.map { |project| [ "#{project.name_en} · #{project.context_en}", project.stack_items.map(&:name) ] },
        [ "Chess bot", [] ],
        [ "This site", [ "Hotwire", "Rails 8", "RSpec", "Kamal", "GitHub Actions", "Turbo" ] ]
      ])
      expect(page).to have_no_css("a.cv-project-repo")
      expect(Project.where(id: game.id)).to be_none
      expect(cv_projects("/pl").last).to eq([ "This site · Ta strona", [ "Hotwire", "Rails 8", "RSpec", "Kamal", "GitHub Actions", "Turbo" ] ])
      expect(page).to have_css(".cv-project-description", text: "Gra w szachy.")
    end

    it "hides the section on the CV once every Project is removed" do
      update(projects.each_with_index.to_h { |project, index| [ index.to_s, { id: project.id, _destroy: "1" } ] })

      expect(Project.count).to eq(0)
      expect(StackItem.count).to eq(0)
      get "/"
      expect(page).to have_no_css("section[aria-labelledby=projects]")
      expect(page).to have_no_css(".cv-nav a[href='#projects']")
    end

    it "re-renders the CV PDF after a save, but not after a failed one" do
      expect { update(projects.each_with_index.to_h { |project, index| [ index.to_s, kept(project).merge(description_en: "#{project.description_en}!") ] }) }
        .to have_enqueued_job(CvPdfJob)
      expect { update("0" => { name_en: "", position: "9", _destroy: "0" }) }.not_to have_enqueued_job(CvPdfJob)
    end

    it "saves an empty section without parameters" do
      Project.destroy_all

      patch "/admin/projects"

      expect(response).to redirect_to("/admin/projects")
    end

    it "keeps every row with the errors when one is invalid, and saves nothing" do
      update(
        "0" => { **kept(site), name_en: "Renamed", stack_items_attributes: site.stack_items.to_h { [ _1.id.to_s, { id: _1.id, _destroy: "1" } ] } },
        "1" => { **kept(game), url: "ftp://example.com" },
        "2" => { name_en: "", description_en: "", position: "9", _destroy: "0", stack_items_attributes: { "0" => { name: "", position: "0" } } }
      )

      expect(response).to have_http_status(:unprocessable_content)
      alert = page.find("[role=alert]")
      expect(alert).to have_text("Project #{game.position + 1}: URL is invalid")
      expect(alert).to have_text("Project 5: Name (EN) can't be blank")
      expect(alert).to have_text("Project 5: Description (EN) can't be blank")
      expect(alert).to have_text("Project 5: Stack item can't be blank")
      expect(page).to have_field("Name (EN)", with: "Renamed")
      expect(page).to have_css("[data-nested-rows-target=list] > fieldset[hidden] input[name$='[_destroy]'][value='1']", visible: :all, count: 6)
      expect(page).to have_css("form > div > [data-nested-rows-target=list] > .admin-row", count: 5)
      expect(site.reload.name_en).to eq("shchetkov.dev")
      expect(StackItem.count).to eq(21)
    end

    it "refuses a Project or a stack item from elsewhere" do
      update("0" => { id: 0, name_en: "Forged" })
      expect(response).to have_http_status(:not_found)

      update("0" => { **kept(site), stack_items_attributes: { "0" => { id: game.stack_items.first.id, name: "Moved" } } })
      expect(response).to have_http_status(:not_found)
      expect(game.stack_items.first.reload.name).not_to eq("Moved")
    end

    it "ignores fields it doesn't know" do
      item = site.stack_items.first
      update("0" => { **kept(site), created_at: "2000-01-01", stack_items_attributes: { "0" => { id: item.id, project_id: 0, created_at: "2000-01-01", name: "Changed" } } })

      expect(item.reload).to have_attributes(name: "Changed", project_id: site.id)
      expect([ item.created_at.year, site.reload.created_at.year ]).not_to include(2000)
    end
  end
end
