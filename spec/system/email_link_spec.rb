require "rails_helper"

RSpec.describe "Email link", type: :system, js: true do
  it "puts the address together in the browser" do
    visit "/"

    expect(page).to have_link("val@shchetkov.dev", href: "mailto:val@shchetkov.dev")
  end
end
