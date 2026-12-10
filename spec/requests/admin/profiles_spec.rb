require "rails_helper"

RSpec.describe "Admin Profile page", type: :request do
  let!(:owner) { create(:user) }
  let(:profile) { Profile.instance }

  def page = Capybara.string(response.body)

  def sign_in
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }
  end

  def update(**attributes) = patch "/admin/profile", params: { profile: attributes }

  def links_attributes = profile.links.each_with_index.to_h { |link, i| [ i.to_s, link.slice(:id, :label, :url, :display, :icon, :position) ] }

  it "needs a signed-in Owner" do
    get "/admin/profile"
    expect(response).to redirect_to("/admin/session/new")

    update(first_name: "Mallory")
    expect(response).to redirect_to("/admin/session/new")
    expect(profile.reload.first_name).to eq("Valerii")
  end

  context "when signed in" do
    before { sign_in }

    it "shows every field with the English and Polish values side by side" do
      get "/admin/profile"

      expect(response).to have_http_status(:ok)
      expect(page).to have_field("First name", with: "Valerii")
      expect(page).to have_field("Email", with: profile.email)
      expect(page).to have_checked_field("Open to work")
      %w[Headline Location Work\ setup Summary Meta\ description].each do |field|
        expect(page).to have_field("#{field} (EN)")
        expect(page).to have_field("#{field} (PL)")
      end
      expect(page).to have_field("URL", with: "https://github.com/vschetko")
      expect(page).to have_link("View the CV", href: "/")
      expect(page).to have_link("Profile", href: "/admin/profile")
    end

    it "saves, stays on the form and says so" do
      update(headline_en: "Staff Engineer", headline_pl: "", availability: "open_to_offers")

      expect(response).to redirect_to("/admin/profile")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Saved")
      expect(profile.reload).to have_attributes(headline_en: "Staff Engineer", headline_pl: "", availability: "open_to_offers")
    end

    it "shows the change on the public page right away, with Polish falling back to English" do
      update(headline_en: "Staff Engineer", headline_pl: "", location_pl: "Breslau")

      get "/"
      expect(page).to have_css(".cv-headline", text: "Staff Engineer")
      get "/pl"
      expect(page).to have_css(".cv-headline", text: "Staff Engineer")
      expect(page).to have_css(".cv-location", text: "Breslau")
    end

    it "re-renders the CV PDF after a save, but not after a failed one" do
      expect { update(headline_en: "Staff Engineer") }.to have_enqueued_job(CvPdfJob)
      expect { update(first_name: "") }.not_to have_enqueued_job(CvPdfJob)
    end

    describe "the CV PDF's state" do
      include ActiveSupport::Testing::TimeHelpers

      let(:renderer) { instance_double(CvPdf::Renderer) }
      let(:today) { Time.current.change(hour: 14, min: 2) }

      def status
        get "/admin/profile"
        page.find(".admin-cv-pdf").text
      end

      def render_at(time)
        allow(renderer).to receive(:render) { |directory| CvPdf::PAGES.each_key { File.write(File.join(directory, "#{_1}.pdf"), "%PDF") } }
        travel_to(time) { CvPdf.render(renderer:) }
      end

      def fail_at(time)
        allow(renderer).to receive(:render).and_raise(Ferrum::TimeoutError)
        travel_to(time) { expect { CvPdf.render(renderer:) }.to raise_error(Ferrum::TimeoutError) }
      end

      it "says when nothing has been rendered" do
        expect(status).to eq("CV PDF: Not rendered yet")
      end

      it "says when it was rendered" do
        render_at(today)

        expect(status).to eq("CV PDF: Up to date (rendered 14:02)")
      end

      it "names the day of a render before today" do
        render_at(Time.zone.local(2026, 12, 8, 13, 40))

        expect(status).to eq("CV PDF: Up to date (rendered 8 Dec 13:40)")
      end

      it "shows a render waiting right after a save" do
        render_at(1.minute.ago)
        update(headline_en: "Staff Engineer")

        expect(status).to eq("CV PDF: Rendering…")
      end

      it "says when a render failed, and which version visitors get" do
        render_at(today - 22.minutes)
        fail_at(today)

        expect(status).to eq("CV PDF: Failed at 14:02. Visitors get the version from 13:40.")
        expect(page).to have_css(".admin-cv-pdf-failed")
      end

      it "says when visitors get no PDF because the first render failed" do
        fail_at(today)

        expect(status).to eq("CV PDF: Failed at 14:02. Visitors get no PDF yet.")
      end
    end

    it "adds, removes and reorders the Links" do
      linkedin, github = profile.links
      update(links_attributes: {
        "0" => { id: linkedin.id, _destroy: "1" },
        "1" => { id: github.id, position: 1 },
        "2" => { label: "Blog", url: "https://blog.example.com", display: "blog.example.com", icon: "", position: 0 }
      })

      expect(profile.reload.links.map(&:label)).to eq(%w[Blog GitHub])
      expect(profile.links.first.icon).to be_nil
    end

    it "keeps the form with the errors when a required field is blank" do
      update(first_name: "", email: "nope", links_attributes: { "0" => links_attributes["0"].merge("url" => "javascript:alert(1)") })

      expect(response).to have_http_status(:unprocessable_content)
      expect(page).to have_css("[role=alert]", text: "First name can't be blank")
      expect(page).to have_css("[role=alert]", text: "Email is invalid")
      expect(page).to have_css("[role=alert]", text: "Links url is invalid")
      expect(profile.reload.first_name).to eq("Valerii")
    end

    it "refuses Employed without a current Role, and offers it disabled" do
      get "/admin/profile"
      expect(page).to have_field("Employed", disabled: true)
      expect(page).to have_text("needs a current Role")

      update(availability: "employed")
      expect(response).to have_http_status(:unprocessable_content)
      expect(page).to have_text("Availability can be Employed only while a current Role exists")
      expect(profile.reload).to be_open_to_work
    end

    it "accepts Employed while a current Role exists, and shows the job on the page" do
      role = Experience.newest_first.first.roles.first
      role.update!(end_on: nil)

      get "/admin/profile"
      expect(page).to have_text("shows “#{role.title} @ #{role.experience.company}”")

      update(availability: "employed")
      expect(profile.reload).to be_employed

      get "/"
      expect(page).to have_css(".cv-availability", exact_text: "#{role.title} @ #{role.experience.company}")
      expect(page).to have_no_css(".cv-availability-open")
    end
  end
end
