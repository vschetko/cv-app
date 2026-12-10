require "rails_helper"

RSpec.describe "Admin Experience pages", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let!(:owner) { create(:user) }
  let(:experience) { Experience.find_by!(company: "Flyforsinkelse.dk") }

  def page = Capybara.string(response.body)

  def sign_in
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }
  end

  def update(**attributes) = patch "/admin/experiences/#{experience.id}", params: { experience: attributes }

  def roles_attributes = experience.roles.each_with_index.to_h { |role, i| [ i.to_s, { id: role.id } ] }

  it "needs a signed-in Owner" do
    get "/admin/experiences"
    expect(response).to redirect_to("/admin/session/new")

    get "/admin/experiences/#{experience.id}"
    expect(response).to redirect_to("/admin/session/new")

    post "/admin/experiences", params: { experience: { company: "Mallory Ltd", location_en: "Nowhere" } }
    update(company: "Mallory Ltd")
    delete "/admin/experiences/#{experience.id}"
    expect(response).to redirect_to("/admin/session/new")
    expect(Experience.pluck(:company)).to eq([ "AirHelp", "Flyforsinkelse.dk", "Codica" ])
  end

  context "when signed in" do
    before { sign_in }

    it "lists the Experiences newest first, with their Roles, and marks one without Roles" do
      create(:experience, company: "Draft Ltd")

      get "/admin/experiences"

      expect(response).to have_http_status(:ok)
      expect(page.all(".admin-list-title").map(&:text)).to eq([ "Draft Ltd", "AirHelp", "Flyforsinkelse.dk", "Codica" ])
      expect(page.find(".admin-list-item", text: "Draft Ltd")).to have_text("No Roles: hidden on the CV")
      expect(page.find(".admin-list-item", text: "Flyforsinkelse.dk"))
        .to have_text("Full-stack Developer · Ruby on Rails Developer · Junior Ruby on Rails Developer")
      expect(page).to have_link("Experience", href: "/admin/experiences")
      expect(page).to have_css("nav a[aria-current=page]", text: "Experience")
    end

    it "adds an Experience and opens its page for the Roles and bullets" do
      post "/admin/experiences", params: { experience: { company: "Babbage & Co", location_en: "London", location_pl: "Londyn" } }

      added = Experience.find_by!(company: "Babbage & Co")
      expect(response).to redirect_to("/admin/experiences/#{added.id}")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Added Babbage & Co")
      expect(page).to have_text("No Roles: this Experience is hidden on the CV.")
      expect(page).to have_css("nav a[aria-current=page]", text: "Experience")
      expect(added).to have_attributes(location_en: "London", location_pl: "Londyn")

      get "/"
      expect(page).to have_no_text("Babbage & Co")
    end

    it "keeps the new Experience form with the errors when the company is blank" do
      post "/admin/experiences", params: { experience: { company: "", location_en: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page).to have_css("[role=alert]", text: "Company can't be blank")
      expect(page).to have_css("[role=alert]", text: "Location en can't be blank")
      expect(Experience.count).to eq(3)
    end

    it "shows one form with the company, the location, the Roles newest first and the bullets in order" do
      get "/admin/experiences/#{experience.id}"

      expect(response).to have_http_status(:ok)
      expect(page).to have_css("h1", text: "Flyforsinkelse.dk")
      expect(page).to have_field("Company", with: "Flyforsinkelse.dk")
      expect(page).to have_field("Location (PL)", with: "Wrocław")
      expect(page.all("input[name$='[title]']").map(&:value)).to eq([ "Full-stack Developer", "Ruby on Rails Developer", "Junior Ruby on Rails Developer" ])
      expect(page).to have_css("input[type=month][name$='[start_on]'][value='2020-03']")
      expect(page).to have_css("input[type=month][name$='[end_on]'][value='2023-03']")
      expect(page.all("textarea[name$='[text_en]']").map(&:value)).to eq(experience.bullets.map(&:text_en))
      expect(page).to have_css("form", count: 2)
    end

    it "saves the company, location, Roles and bullets in one go, and the CV shows them" do
      older, *bullets = experience.roles.last, *experience.bullets
      first_bullet, second_bullet = bullets
      update(
        company: "Flyforsinkelse",
        location_pl: "",
        roles_attributes: {
          "0" => { id: older.id, _destroy: "1" },
          "1" => { title: "Tech Lead", start_on: "2023-04", end_on: "" }
        },
        bullets_attributes: {
          "0" => { id: first_bullet.id, position: 1 },
          "1" => { id: second_bullet.id, position: 0, text_pl: "Nowy tekst." },
          "2" => { text_en: "Mentored the team.", text_pl: "", position: 9 }
        }.merge(bullets.drop(2).each_with_index.to_h { |bullet, i| [ (i + 3).to_s, { id: bullet.id, _destroy: "1" } ] })
      )

      expect(response).to redirect_to("/admin/experiences/#{experience.id}")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Saved")
      experience.reload
      expect(experience.roles.map(&:title)).to eq([ "Tech Lead", "Full-stack Developer", "Ruby on Rails Developer" ])
      expect(experience.bullets.map(&:id)).to eq([ second_bullet.id, first_bullet.id, experience.bullets.last.id ])

      get "/pl"
      card = page.find("article.cv-card", text: "Flyforsinkelse")
      expect(card).to have_css("h3", text: "Flyforsinkelse · Wrocław, Poland")
      expect(card.all(".cv-role-title").map(&:text)).to eq([ "Tech Lead", "Full-stack Developer", "Ruby on Rails Developer" ])
      expect(card.all(".cv-bullets li").map(&:text)).to eq([ "Nowy tekst.", first_bullet.text_pl.squish, "Mentored the team." ])
    end

    it "moves the Updated date when the Owner saves an Experience" do
      travel_to(Time.zone.parse("2027-02-03 10:00")) { update(location_en: "Copenhagen") }

      get "/"
      expect(page).to have_css('footer time[datetime="2027-02-03"]')
    end

    it "keeps the form with the errors and saves nothing when something is wrong" do
      update(
        company: "",
        roles_attributes: {
          "0" => { id: experience.roles.first.id, end_on: "" },
          "1" => { title: "Second current", start_on: "2024-01" },
          "2" => { title: "Backwards", start_on: "2024-05", end_on: "2024-01" }
        },
        bullets_attributes: { "0" => { id: experience.bullets.first.id, text_en: "" } }
      )

      expect(response).to have_http_status(:unprocessable_content)
      alert = page.find("[role=alert]")
      expect(alert).to have_text("Company can't be blank")
      expect(alert).to have_text("Only one Role can be current: give the others an end month")
      expect(alert).to have_text("Role end month can't be before the start month")
      expect(alert).to have_text("Bullet text (EN) can't be blank")
      expect(page).to have_css("h1", text: "Flyforsinkelse.dk")
      expect(page).to have_field("Title", with: "Backwards")
      expect(experience.reload.company).to eq("Flyforsinkelse.dk")
      expect(experience.roles.count).to eq(3)
    end

    it "makes a Role current, so the Owner can choose Employed" do
      update(roles_attributes: { "0" => { id: experience.roles.first.id, end_on: "" } })

      get "/admin/profile"
      expect(page).to have_text("shows “Full-stack Developer @ Flyforsinkelse.dk”")
    end

    it "deletes an Experience with its Roles and bullets" do
      delete "/admin/experiences/#{experience.id}"

      expect(response).to redirect_to("/admin/experiences")
      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Deleted Flyforsinkelse.dk")
      expect(Experience.pluck(:company)).to eq([ "AirHelp", "Codica" ])
      expect(Role.where(experience_id: experience.id)).to be_empty
      expect(Bullet.where(experience_id: experience.id)).to be_empty
    end

    it "re-renders the CV PDF after adding, saving or deleting an Experience, but not after a failed save" do
      expect { post "/admin/experiences", params: { experience: { company: "Babbage & Co", location_en: "London" } } }.to have_enqueued_job(CvPdfJob)
      expect { update(company: "Flyforsinkelse") }.to have_enqueued_job(CvPdfJob)
      expect { post "/admin/experiences", params: { experience: { company: "" } } }.not_to have_enqueued_job(CvPdfJob)
      expect { update(company: "") }.not_to have_enqueued_job(CvPdfJob)
      expect(response).to have_http_status(:unprocessable_content)
      expect { delete "/admin/experiences/#{experience.id}" }.to have_enqueued_job(CvPdfJob)
    end

    it "asks before deleting" do
      get "/admin/experiences"

      expect(page).to have_css("form[data-turbo-confirm='Delete Codica with its Roles and bullets?'] button", text: "Delete")
    end
  end
end
