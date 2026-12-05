require "rails_helper"

RSpec.describe "Coming-soon page", type: :request do
  it "shows the owner's name and that the site is coming soon" do
    get root_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Valerii Shchetko")
    expect(response.body).to include("Coming soon")
  end

  it "asks search engines not to index the placeholder" do
    get root_path

    page = Capybara.string(response.body)
    expect(page).to have_css('meta[name="robots"][content="noindex"]', visible: :all)
  end
end
