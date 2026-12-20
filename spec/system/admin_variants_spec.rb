require "rails_helper"

RSpec.describe "Variants in the Admin area", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  def link_field = find("section[aria-labelledby=variant-link] input[readonly]")

  before do
    create(:user)
    csp_violations
    visit "/admin/variants"
    fill_in "Email address", with: "owner@example.com"
    fill_in "Password", with: "correct horse battery staple"
    click_button "Sign in"
    expect(page).to have_css("h1", text: "Variants")
  end

  it "adds a Variant, tailors it and opens it through its link" do
    expect(page).to have_text("No Variants yet.")
    fill_in "Company", with: "Acme Corp"
    select "Polish", from: "Default language"
    click_button "Add Variant"
    expect(page).to have_css(".admin-flash-notice", text: "Added Acme Corp")

    fill_in "Summary (PL)", with: "Dopasowane do Acme."
    fill_in "Why (EN)", with: "Acme builds trains."
    fill_in "Phone", with: "+48 600 100 200"
    click_button "Save"
    expect(page).to have_css(".admin-flash-notice", text: "Saved")

    variant = Variant.find_by!(company: "Acme Corp")
    expect(link_field.value).to eq("#{Capybara.current_session.server.base_url}/pl?for=acme-corp-#{variant.token}")
    visit link_field.value
    expect(page).to have_css(".cv-summary", text: "Dopasowane do Acme.")
    expect(page).to have_css("h2#why", text: /Dlaczego Acme Corp/i)
    expect(page).to have_css('a[href="tel:+48600100200"]')
    expect(csp_violations).to be_empty
  end

  it "highlights and hides parts of the CV, and the Variant shows them" do
    variant = create(:variant, company: "Acme Corp")
    visit "/admin/variants/#{variant.id}"

    within("[role=radiogroup]", text: "Redis") { choose "Highlight", allow_label_click: true }
    within("[role=radiogroup]", text: "MySQL") { choose "Hide", allow_label_click: true }
    within("[role=radiogroup]", text: "Codica") { choose "Highlight", allow_label_click: true }
    within("[role=radiogroup]", text: "shipIT") { choose "Hide", allow_label_click: true }
    click_button "Save"
    expect(page).to have_css(".admin-flash-notice", text: "Saved")
    expect(find("[role=radiogroup]", text: "Redis")).to have_checked_field("Highlight", visible: :all)

    visit link_field.value
    data = find(".cv-skills dt", exact_text: "Data").find(:xpath, "..")
    expect(data.all(".cv-chip").map(&:text).first(2)).to eq(%w[Redis PostgreSQL])
    expect(data).to have_css(".cv-chip.cv-highlight", exact_text: "Redis")
    expect(data).to have_no_text("MySQL")
    expect(page).to have_css(".cv-card.cv-highlight h3", text: "Codica")
    expect(page).to have_no_text("shipIT")
    expect(csp_violations).to be_empty
  end

  it "makes a new link and deletes the Variant after asking" do
    variant = create(:variant, company: "Acme Corp")
    old_link = variant.link_param
    visit "/admin/variants/#{variant.id}"

    dismiss_confirm { click_button "Regenerate link" }
    expect(variant.reload.link_param).to eq(old_link)

    accept_confirm("Make a new link for Acme Corp? The old link will show the Base CV.") { click_button "Regenerate link" }
    expect(page).to have_css(".admin-flash-notice", text: "Made a new link")
    expect(link_field.value).to end_with("?for=#{variant.reload.link_param}")
    expect(variant.link_param).not_to eq(old_link)

    dismiss_confirm { click_button "Delete" }
    expect(Variant.where(id: variant.id)).to exist

    accept_confirm("Delete the Variant for Acme Corp? Its link will show the Base CV.") { click_button "Delete" }
    expect(page).to have_css(".admin-flash-notice", text: "Deleted Acme Corp")
    expect(page).to have_text("No Variants yet.")
    expect(csp_violations).to be_empty
  end

  it "fits a narrow window, centred" do
    variant = create(:variant, company: "Acme Corp")
    original_size = page.current_window.size
    page.current_window.resize_to(375, 800)

    [ "/admin/variants", "/admin/variants/#{variant.id}" ].each do |path|
      visit path
      expect(page.evaluate_script("document.documentElement.scrollWidth <= document.documentElement.clientWidth")).to be(true), path
    end

    page.current_window.resize_to(1400, 1000)
    left, right = page.evaluate_script(<<~JS)
      (main => [main.left, document.documentElement.clientWidth - main.right])(document.querySelector("main").getBoundingClientRect())
    JS
    expect(left).to be > 0
    expect(left).to be_within(1).of(right)
  ensure
    page.current_window.resize_to(*original_size) if original_size
  end
end
