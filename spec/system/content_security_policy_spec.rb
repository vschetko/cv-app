require "rails_helper"

RSpec.describe "Content Security Policy", type: :system, js: true do
  def csp_violations
    page.driver.browser.logs.get(:browser).map(&:message).grep(/Content Security Policy/i)
  end

  before { csp_violations }

  after do
    page.execute_script("localStorage.clear()")
  end

  it "lets the CV and its switches run without violations" do
    visit "/"
    expect(page).to have_css("html[lang='en']", visible: :all)

    find(".cv-theme", match: :first).click
    expect(page).to have_css("html[data-theme='light']", visible: :all)

    find(".cv-language a").click
    expect(page).to have_css("html[lang='pl']", visible: :all)

    find(".cv-theme", match: :first).click
    expect(page).to have_css("html[data-theme='dark']", visible: :all)

    visit "/pl"
    expect(page).to have_css("html[lang='pl']", visible: :all)

    expect(csp_violations).to be_empty
  end
end
