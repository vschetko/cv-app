require "rails_helper"

RSpec.describe "Admin Education page", type: :request do
  let!(:owner) { create(:user) }
  let(:imported) { Education.sole }

  def page = Capybara.string(response.body)

  def sign_in
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }
  end

  def update(rows) = patch "/admin/education", params: { education: { educations_attributes: rows } }

  def new_entry(**attributes)
    { degree_en: "BSc Mathematics", degree_pl: "", school_en: "University of London", school_pl: "",
      start_year: "2004", end_year: "2008", _destroy: "0", **attributes }
  end

  it "needs a signed-in Owner" do
    get "/admin/education"
    expect(response).to redirect_to("/admin/session/new")

    update("0" => { id: imported.id, _destroy: "1" })
    expect(response).to redirect_to("/admin/session/new")
    expect(Education.count).to eq(1)
  end

  context "when signed in" do
    before { sign_in }

    it "shows each entry with the English and Polish values side by side" do
      get "/admin/education"

      expect(response).to have_http_status(:ok)
      expect(page).to have_field("Degree (EN)", with: imported.degree_en)
      expect(page).to have_field("Degree (PL)", with: imported.degree_pl)
      expect(page).to have_field("School (EN)", with: imported.school_en)
      expect(page).to have_field("School (PL)", with: imported.school_pl)
      expect(page).to have_field("Start year", with: imported.start_year.to_s)
      expect(page).to have_field("End year", with: imported.end_year.to_s)
      expect(page).to have_css("template", visible: :all)
      expect(page).to have_link("Education", href: "/admin/education")
      expect(page.all("nav a").map(&:text)).to eq([ "Admin area", "Profile", "Skills", "Experience", "Education", "Languages", "Projects", "Revisions", "Variants" ])
    end

    it "edits, adds and removes entries in one save, and the page lists them newest first" do
      update(
        "0" => { id: imported.id, degree_en: "Master of Science", end_year: "2016" },
        "1" => new_entry,
        "2" => new_entry(degree_en: "PhD", start_year: "2017", end_year: "2021"),
        "3" => new_entry(degree_en: "Dropped", _destroy: "1")
      )

      expect(response).to redirect_to("/admin/education")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Saved")
      expect(Education.newest_first.pluck(:degree_en)).to eq([ "PhD", "Master of Science", "BSc Mathematics" ])

      get "/"
      expect(page.all("section[aria-labelledby=education] strong").map(&:text))
        .to eq([ "PhD", "Master of Science", "BSc Mathematics" ])
    end

    it "removes an entry, also the last one" do
      update("0" => { id: imported.id, _destroy: "1" })

      expect(response).to redirect_to("/admin/education")
      expect(Education.count).to eq(0)

      get "/admin/education"
      expect(page).to have_no_field("Degree (EN)")
    end

    it "re-renders the CV PDF after a save, but not after a failed one" do
      expect { update("0" => { id: imported.id, degree_en: "Renamed" }) }.to have_enqueued_job(CvPdfJob)
      expect { update("0" => new_entry(degree_en: "")) }.not_to have_enqueued_job(CvPdfJob)
    end

    it "saves an empty section without parameters" do
      Education.delete_all

      patch "/admin/education"

      expect(response).to redirect_to("/admin/education")
    end

    it "keeps every row, saved or not, with the errors when one is invalid, and saves nothing" do
      update(
        "0" => { id: imported.id, degree_en: "Renamed", end_year: "2010" },
        "1" => new_entry(degree_en: ""),
        "2" => new_entry(degree_en: "Kept", school_en: "Still here")
      )

      expect(response).to have_http_status(:unprocessable_content)
      expect(page).to have_css("[role=alert]", text: "Education 1: End year can't be before the start year")
      expect(page).to have_css("[role=alert]", text: "Education 2: Degree (EN) can't be blank")
      expect(page).to have_field("Degree (EN)", with: "Renamed")
      expect(page).to have_field("School (EN)", with: "Still here")
      expect(page).to have_css("[data-nested-rows-target=list] > .admin-row", count: 3)
      expect(imported.reload.degree_en).not_to eq("Renamed")
      expect(Education.count).to eq(1)
    end

    it "keeps a removed entry hidden and removed when the form comes back with errors" do
      update("0" => { id: imported.id, _destroy: "1" }, "1" => new_entry(end_year: "1999"))

      expect(response).to have_http_status(:unprocessable_content)
      expect(page).to have_css("fieldset.admin-row[hidden] input[name$='[_destroy]'][value='1']", visible: :all)
      expect(Education.count).to eq(1)
    end

    it "refuses an entry that isn't Education" do
      update("0" => { id: 0, degree_en: "Forged" })

      expect(response).to have_http_status(:not_found)
    end

    it "ignores fields it doesn't know" do
      update("0" => { id: imported.id, created_at: "2000-01-01", degree_en: "Changed" })

      expect(imported.reload).to have_attributes(degree_en: "Changed")
      expect(imported.created_at.year).not_to eq(2000)
    end
  end
end
