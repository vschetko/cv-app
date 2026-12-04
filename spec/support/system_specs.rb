# System specs run with rack_test (fast, no browser) by default.
# Tag a spec with `js: true` to run it in headless Chrome, only for
# features that need JavaScript (countdown, drag-to-reorder).
RSpec.configure do |config|
  config.before(:each, type: :system) do
    driven_by :rack_test
  end

  config.before(:each, :js, type: :system) do
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1000 ]
  end
end
