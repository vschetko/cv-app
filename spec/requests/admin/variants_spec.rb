require "rails_helper"

RSpec.describe "Admin Variant pages", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let!(:owner) { create(:user) }
  let!(:variant) { create(:variant, company: "Acme Corp") }

  def page = Capybara.string(response.body)

  def sign_in
    post "/admin/session", params: { email_address: owner.email_address, password: "correct horse battery staple" }
  end

  def update(**attributes) = patch "/admin/variants/#{variant.id}", params: { variant: attributes }

  it "needs a signed-in Owner" do
    token = variant.token

    get "/admin/variants"
    expect(response).to redirect_to("/admin/session/new")
    get "/admin/variants/#{variant.id}"
    expect(response).to redirect_to("/admin/session/new")

    post "/admin/variants", params: { variant: { company: "Mallory Ltd" } }
    update(company: "Mallory Ltd")
    post "/admin/variants/#{variant.id}/regenerate_link"
    delete "/admin/variants/#{variant.id}"
    expect(response).to redirect_to("/admin/session/new")
    expect(Variant.pluck(:company, :token)).to eq([ [ "Acme Corp", token ] ])
  end

  context "when signed in" do
    before { sign_in }

    it "lists the Variants newest first, each with its default language and its link in that language" do
      create(:variant, company: "Babbage & Co", default_locale: "pl")

      get "/admin/variants"

      expect(response).to have_http_status(:ok)
      expect(page.all(".admin-list-title").map(&:text)).to eq([ "Babbage & Co", "Acme Corp" ])
      babbage = Variant.find_by!(company: "Babbage & Co")
      expect(page.find(".admin-list-item", text: "Babbage & Co")).to have_text("Opens in Polish")
      expect(page).to have_field("Link for Babbage & Co", with: "http://www.example.com/pl?for=babbage-co-#{babbage.token}", readonly: true, enable_aria_label: true)
      expect(page).to have_field("Link for Acme Corp", with: "http://www.example.com/?for=acme-corp-#{variant.token}", readonly: true, enable_aria_label: true)
      expect(page).to have_css("nav a[aria-current=page]", text: "Variants")
      expect(page.all(".admin-nav a").map(&:text).last(2)).to eq(%w[Revisions Variants])
    end

    it "shows each Variant's page views, CV PDF downloads and last Visit on the list" do
      travel_to Time.zone.local(2026, 12, 11, 15, 0) do
        visited = create(:variant, company: "Babbage & Co")
        visited.visits.create!(locale: "en", created_at: 2.days.ago)
        visited.visits.create!(locale: "pl", created_at: 1.day.ago)
        visited.visits.create!(locale: "pl", pdf: true, created_at: 2.hours.ago)
        variant.visits.create!(locale: "en", pdf: true, created_at: 3.days.ago)
        create(:variant, company: "Clockwork Ltd")

        queries = []
        counter = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("variant_visits") }
        ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "/admin/variants" }

        expect(page.find(".admin-list-item", text: "Babbage & Co")).to have_text("2 page views · 1 CV PDF download · last Visit 13:00")
        expect(page.find(".admin-list-item", text: "Acme Corp")).to have_text("0 page views · 1 CV PDF download · last Visit 8 Dec 15:00")
        expect(page.find(".admin-list-item", text: "Clockwork Ltd")).to have_text("No Visits yet")
        expect(queries.size).to eq(1)
      end
    end

    it "shows the Variant's counts and its 20 latest Visits before Delete" do
      travel_to Time.zone.local(2026, 12, 11, 15, 0) do
        21.times { |i| variant.visits.create!(locale: "en", created_at: (30 - i).days.ago) }
        variant.visits.create!(locale: "pl", pdf: true, created_at: 10.minutes.ago)

        get "/admin/variants/#{variant.id}"

        block = page.find("section[aria-labelledby=variant-visits]")
        expect(block).to have_css("h2", text: "Visits")
        expect(block).to have_text("A company's mail scanner may add a Visit right after the link is sent.")
        expect(block).to have_text("21 page views · 1 CV PDF download · last Visit 14:50")
        rows = block.all("tbody tr").map { |row| row.all("td").map(&:text) }
        expect(rows.size).to eq(20)
        expect(rows.first(2)).to eq([ [ "14:50", "PL", "CV PDF" ], [ "1 Dec 15:00", "EN", "Page" ] ])
        expect(rows.last).to eq([ "13 Nov 15:00", "EN", "Page" ])
        expect(page).to have_css("section[aria-labelledby=variant-link] ~ section[aria-labelledby=variant-visits] + form.admin-delete")
      end
    end

    it "shows no Visits yet on a new Variant's page" do
      get "/admin/variants/#{variant.id}"

      block = page.find("section[aria-labelledby=variant-visits]")
      expect(block).to have_text("No Visits yet")
      expect(block).to have_no_css("table")
    end

    it "adds a Variant and opens its page" do
      post "/admin/variants", params: { variant: { company: "Babbage & Co", default_locale: "pl" } }

      added = Variant.find_by!(company: "Babbage & Co")
      expect(added.default_locale).to eq("pl")
      expect(response).to redirect_to("/admin/variants/#{added.id}")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Added Babbage & Co")
      expect(page).to have_css("h1", text: "Babbage & Co")
      expect(page).to have_css("nav a[aria-current=page]", text: "Variants")
    end

    it "keeps the new Variant form with the errors when the company is taken" do
      post "/admin/variants", params: { variant: { company: "ACME CORP", default_locale: "en" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page).to have_css("[role=alert]", text: "Company has already been taken")
      expect(page).to have_field("Company", with: "ACME CORP")
      expect(Variant.count).to eq(1)
    end

    it "shows one form with every field, then the link in the default language" do
      variant.update!(default_locale: "pl", summary_en: "Tailored.", why_pl: "Bo tak.", email: "acme@example.com", phone: "+48 600 100 200")

      get "/admin/variants/#{variant.id}"

      expect(response).to have_http_status(:ok)
      expect(page).to have_css("h1", text: "Acme Corp")
      form = page.find("form.admin-form")
      expect(form).to have_field("Company", with: "Acme Corp")
      expect(form).to have_select("Default language", selected: "Polish", options: %w[English Polish])
      expect(form).to have_field("Summary (EN)", with: "Tailored.")
      expect(form).to have_field("Summary (PL)", with: "")
      expect(form).to have_field("Why (EN)", with: "")
      expect(form).to have_field("Why (PL)", with: "Bo tak.")
      expect(form).to have_field("Email", with: "acme@example.com")
      expect(form).to have_field("Phone", with: "+48 600 100 200")
      expect(form).to have_button("Save", count: 1)

      link = "http://www.example.com/pl?for=acme-corp-#{variant.token}"
      block = page.find("section[aria-labelledby=variant-link]")
      expect(block).to have_text("Opens in Polish")
      expect(block).to have_field(with: link, readonly: true, enable_aria_label: true)
      expect(block).to have_link("Open the Variant", href: link)
      expect(block.find_link("Open the Variant")[:target]).to eq("_blank")
      expect(block).to have_css("form[action='/admin/variants/#{variant.id}/regenerate_link'][data-turbo-confirm] button", text: "Regenerate link")
      expect(page).to have_css("form.admin-form + section[aria-labelledby=variant-link] ~ form.admin-delete button", text: "Delete")
    end

    it "saves every field, and the Variant page shows them" do
      update(company: "Acme Industries", default_locale: "pl", summary_en: "Tailored.", summary_pl: "Dopasowane.",
        why_en: "Trains.", why_pl: "Pociągi.", email: "Acme@Example.com", phone: " +48 600 100 200 ")

      expect(response).to redirect_to("/admin/variants/#{variant.id}")
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Saved")
      expect(variant.reload).to have_attributes(company: "Acme Industries", default_locale: "pl", summary_pl: "Dopasowane.",
        why_en: "Trains.", email: "acme@example.com", phone: "+48 600 100 200")

      get "/pl", params: { for: variant.link_param }
      body = Capybara.string(response.body)
      expect(body).to have_css(".cv-summary", text: "Dopasowane.")
      expect(body).to have_css("h2#why", text: "Dlaczego Acme Industries")
      expect(body).to have_css('a[href="tel:+48600100200"]')
    end

    it "keeps the form with the errors and the saved link when something is wrong" do
      link = "http://www.example.com/?for=acme-corp-#{variant.token}"

      update(company: "", why_en: "a" * 501, email: "nope", phone: "call me")

      expect(response).to have_http_status(:unprocessable_content)
      alert = page.find("[role=alert]")
      expect(alert).to have_text("Company can't be blank")
      expect(alert).to have_text("Why (EN) is too long (maximum is 500 characters)")
      expect(alert).to have_text("Email is invalid")
      expect(alert).to have_text("Phone is invalid")
      expect(page).to have_css("h1", text: "Acme Corp")
      expect(page).to have_field("Phone", with: "call me")
      expect(page.find("section[aria-labelledby=variant-link]")).to have_field(with: link)
      expect(variant.reload.company).to eq("Acme Corp")
    end

    it "makes a new link, after which the old one shows the Base CV" do
      old_link = variant.link_param

      post "/admin/variants/#{variant.id}/regenerate_link"

      expect(response).to redirect_to("/admin/variants/#{variant.id}")
      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Made a new link. The old one now shows the Base CV.")
      expect(variant.reload.link_param).not_to eq(old_link)
      expect(page).to have_field(with: "http://www.example.com/?for=#{variant.link_param}")

      get "/", params: { for: old_link }
      expect(Capybara.string(response.body)).to have_css('link[rel="canonical"]', visible: :all)
    end

    it "deletes a Variant with its choices and visits" do
      variant.choices.create!(item_type: "Skill", item_id: 1, choice: "hide")
      variant.visits.create!(locale: "en")

      delete "/admin/variants/#{variant.id}"

      expect(response).to redirect_to("/admin/variants")
      expect(response).to have_http_status(:see_other)
      follow_redirect!
      expect(page).to have_css(".admin-flash-notice", text: "Deleted Acme Corp")
      expect(Variant.count).to eq(0)
      expect(VariantChoice.count + VariantVisit.count).to eq(0)
    end

    it "asks before making a new link or deleting" do
      get "/admin/variants/#{variant.id}"

      expect(page).to have_css("form[data-turbo-confirm='Make a new link for Acme Corp? The old link will show the Base CV.'] button", text: "Regenerate link")
      expect(page).to have_css("form[data-turbo-confirm='Delete the Variant for Acme Corp? Its link will show the Base CV.'] button", text: "Delete")
    end

    it "makes no Revision and doesn't re-render the CV PDF" do
      expect {
        post "/admin/variants", params: { variant: { company: "Babbage & Co", default_locale: "en" } }
        update(summary_en: "Tailored.")
        delete "/admin/variants/#{variant.id}"
      }.not_to change(Revision, :count)
      expect(CvPdfJob).not_to have_been_enqueued
    end
  end
end
