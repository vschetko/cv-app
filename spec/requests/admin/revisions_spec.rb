require "rails_helper"

RSpec.describe "Admin Revisions pages", type: :request do
  let!(:owner) { create(:user) }
  let(:profile) { Profile.instance }
  let(:imported) { Revision.order(:id).first }

  def page = Capybara.string(response.body)

  def sign_in
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }
  end

  def save_headline(headline)
    patch "/admin/profile", params: { profile: { headline_en: headline } }
  end

  it "needs a signed-in Owner" do
    get "/admin/revisions"
    expect(response).to redirect_to("/admin/session/new")

    post "/admin/revisions/#{imported.id}/restore"
    expect(response).to redirect_to("/admin/session/new")
    expect(Revision.count).to eq(1)
  end

  context "when signed in" do
    before { sign_in }

    it "lists every change to the CV, newest first, with what changed" do
      save_headline("Staff Engineer")
      patch "/admin/languages", params: { language: { languages_attributes: Language.ordered.each_with_index.to_h { |language, i| [ i.to_s, { id: language.id, position: -i, _destroy: "0" } ] } } }

      get "/admin/revisions"

      expect(page.all(".admin-list-item p").map(&:text)).to eq([
        "Languages · Polish: Order; Languages · Ukrainian: Order; Languages · Russian: Order",
        "Profile: Headline (EN)",
        "Imported the Base CV"
      ])
      expect(page).to have_css("nav a[aria-current=page]", text: "Revisions")
    end

    it "shows what the newest Revision changed, as the current CV, with nothing to restore" do
      original = profile.headline_en
      save_headline("Staff Engineer")

      get "/admin/revisions"
      expect(page.find(".admin-list-item", text: "Profile: Headline (EN)")).to have_css(".admin-mark", text: "Current CV")

      get "/admin/revisions/#{Revision.maximum(:id)}"
      expect(page).to have_css("h2", text: "What this Revision changed")
      row = page.find("tbody tr")
      expect(row.find("th").text).to eq("Profile · Headline (EN)")
      expect(row.all("td").map(&:text)).to eq([ original, "Staff Engineer" ])
      expect(page).to have_text("This is the CV as it is now.")
      expect(page).to have_no_button("Restore this Revision")
    end

    it "shows what restoring an older Revision would change" do
      original = profile.headline_en
      save_headline("Staff Engineer")
      removed = Experience.newest_first.last
      Revision.record { removed.destroy! }

      get "/admin/revisions/#{imported.id}"

      expect(page).to have_css("h2", text: "Restoring it would change")
      expect(page.all("thead th").map(&:text)).to eq([ "Where", "Now", "After restoring" ])
      rows = page.all("tbody tr").map { [ it.find("th").text, *it.all("td").map(&:text) ] }
      expect(rows).to include([ "Profile · Headline (EN)", "Staff Engineer", original ])
      expect(rows).to include([ "Experience · #{removed.company}", "Not there", removed.company ])
      expect(page).to have_button("Restore this Revision")
      expect(page.find("form[action='/admin/revisions/#{imported.id}/restore']")["data-turbo-confirm"]).to include("Replace the whole CV")
    end

    it "restores a Revision, records the restore and re-renders the PDF" do
      original = profile.headline_en
      save_headline("Staff Engineer")

      expect { post "/admin/revisions/#{imported.id}/restore" }.to change(Revision, :count).by(1).and have_enqueued_job(CvPdfJob)

      expect(response).to redirect_to("/admin/revisions")
      expect(profile.reload.headline_en).to eq(original)
      follow_redirect!
      expect(page).to have_css(".admin-flash", text: "Restored the CV as it was at")
      expect(page).to have_css(".admin-mark", text: "Restored from")
      get "/"
      expect(response.body).to include(original)
    end

    it "says so when the CV already matches the Revision" do
      original = profile.headline_en
      save_headline("Staff Engineer")
      save_headline(original)

      get "/admin/revisions/#{imported.id}"
      expect(page).to have_text("The CV is the same now as in this Revision")
      expect(page).to have_no_button("Restore this Revision")

      expect { post "/admin/revisions/#{imported.id}/restore" }.not_to change(Revision, :count)
      follow_redirect!
      expect(page).to have_css(".admin-flash", text: "Nothing to restore")
    end
  end
end
