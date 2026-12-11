require "rails_helper"

RSpec.describe "Language switch on a Variant page", type: :system, js: true do
  let(:variant) { create(:variant, why_en: "Acme builds trains.", why_pl: "Acme buduje pociągi.") }

  def scroll_to_section(id)
    page.execute_script("window.scrollTo({ top: document.getElementById('#{id}').getBoundingClientRect().top + window.scrollY - 10, behavior: 'instant' })")
  end

  it "keeps the Variant's link and the section being read" do
    visit "/?for=#{variant.link_param}"
    scroll_to_section("experience")
    expect(page).to have_css(".cv-language a[href='/pl?for=#{variant.link_param}#experience']")
    expect(page).to have_css(".cv-footer-pickers a[href='/pl?for=#{variant.link_param}#experience']")

    find(".cv-language a").click
    expect(page).to have_css("html[lang='pl']", visible: :all)
    expect(page).to have_css("h2#why", text: /Dlaczego Acme Corp/i)
    expect(page.evaluate_script("location.search")).to eq("?for=#{variant.link_param}")
    expect(page.evaluate_script("location.hash")).to eq("#experience")

    scroll_to_section("why")
    expect(page).to have_css(".cv-language a[href='/?for=#{variant.link_param}#why']")
  end
end
