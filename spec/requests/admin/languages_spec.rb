require "rails_helper"

RSpec.describe "Admin Languages page", type: :request do
  let!(:owner) { create(:user) }
  let(:english) { Language.find_by!(name_en: "English") }
  let(:polish) { Language.find_by!(name_en: "Polish") }

  def page = Capybara.string(response.body)

  def sign_in
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }
  end

  def update(rows) = patch "/admin/languages", params: { language: { languages_attributes: rows } }

  def kept(language, position) = { id: language.id, position:, _destroy: "0" }

  def chips(path)
    get path
    page.all("section[aria-labelledby=languages] .cv-chip").map(&:text)
  end

  it "needs a signed-in Owner" do
    get "/admin/languages"
    expect(response).to redirect_to("/admin/session/new")

    update("0" => { id: english.id, _destroy: "1" })
    expect(response).to redirect_to("/admin/session/new")
    expect(Language.count).to eq(4)
  end

  context "when signed in" do
    before { sign_in }

    it "shows each Language in order, with its names side by side and its level from the list" do
      get "/admin/languages"

      expect(response).to have_http_status(:ok)
      expect(page.all("[data-nested-rows-target=list] input[name$='[name_en]']").map(&:value))
        .to eq(%w[English Polish Ukrainian Russian])
      expect(page).to have_field("Name (PL)", with: "angielski")
      expect(page).to have_select("Level", selected: "C1", options: %w[A1 A2 B1 B2 C1 C2 native])
      expect(page).to have_css("template", visible: :all)
      expect(page.all("nav a").map(&:text)).to eq([ "Admin area", "Profile", "Skills", "Experience", "Education", "Languages", "Projects", "Revisions", "Variants" ])
    end

    it "edits, adds, reorders and removes Languages in one save" do
      ukrainian, russian = Language.where(name_en: %w[Ukrainian Russian]).order(:position)

      update(
        "0" => kept(polish, 0).merge(level: "c1"),
        "1" => kept(english, 1).merge(name_pl: "Angielski", level: "c2"),
        "2" => kept(ukrainian, 2),
        "3" => { name_en: "German", name_pl: "niemiecki", level: "a2", position: 3, _destroy: "0" },
        "4" => kept(russian, 4).merge(_destroy: "1"),
        "5" => { name_en: "Dropped", level: "b1", position: 5, _destroy: "1" }
      )

      expect(response).to redirect_to("/admin/languages")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Saved")
      expect(chips("/")).to eq([ "Polish: C1", "English: C2", "Ukrainian: native", "German: A2" ])
      expect(chips("/pl")).to eq([ "polski: C1", "Angielski: C2", "ukraiński: ojczysty", "niemiecki: A2" ])
    end

    it "removes every Language, and the CV leaves out the section" do
      update(Language.all.each_with_index.to_h { |language, index| [ index.to_s, { id: language.id, _destroy: "1" } ] })

      expect(response).to redirect_to("/admin/languages")
      expect(Language.count).to eq(0)
      get "/"
      expect(page).to have_no_css("section[aria-labelledby=languages]")
    end

    it "re-renders the CV PDF after a save that changes something, but not after a failed one" do
      expect { update(Language.ordered.each_with_index.to_h { |language, i| [ i.to_s, kept(language, i) ] }) }.not_to have_enqueued_job(CvPdfJob)
      expect { update(Language.ordered.each_with_index.to_h { |language, i| [ i.to_s, kept(language, -i) ] }) }.to have_enqueued_job(CvPdfJob)
      expect { update("0" => { name_en: "", level: "b1", position: 0, _destroy: "0" }) }.not_to have_enqueued_job(CvPdfJob)
    end

    it "saves an empty section without parameters" do
      Language.delete_all

      patch "/admin/languages"

      expect(response).to redirect_to("/admin/languages")
    end

    it "keeps every row in the order sent, with the errors, when one is invalid, and saves nothing" do
      update(
        "0" => kept(polish, 0).merge(name_en: "Renamed"),
        "1" => kept(english, 1).merge(level: "fluent"),
        "2" => { name_en: "", level: "b1", position: 2, _destroy: "0" },
        "3" => kept(Language.find_by!(name_en: "Ukrainian"), 3),
        "4" => kept(Language.find_by!(name_en: "Russian"), 4)
      )

      expect(response).to have_http_status(:unprocessable_content)
      expect(page).to have_css("[role=alert]", text: "Language 2: Level is not included in the list")
      expect(page).to have_css("[role=alert]", text: "Language 3: Name (EN) can't be blank")
      expect(page.all("[data-nested-rows-target=list] input[name$='[name_en]']").map(&:value)).to eq([ "Renamed", "English", "", "Ukrainian", "Russian" ])
      expect(polish.reload.name_en).to eq("Polish")
      expect(Language.count).to eq(4)
    end

    it "keeps a removed Language hidden and removed when the form comes back with errors" do
      update("0" => { id: english.id, _destroy: "1" }, "1" => { name_en: "German", level: "", position: 4, _destroy: "0" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(page).to have_css("fieldset.admin-row[hidden] input[name$='[_destroy]'][value='1']", visible: :all)
      expect(Language.count).to eq(4)
    end

    it "refuses a row that isn't a Language" do
      update("0" => { id: 0, name_en: "Forged" })

      expect(response).to have_http_status(:not_found)
    end

    it "ignores fields it doesn't know" do
      update("0" => { id: english.id, created_at: "2000-01-01", name_en: "British English" })

      expect(english.reload.name_en).to eq("British English")
      expect(english.created_at.year).not_to eq(2000)
    end
  end
end
