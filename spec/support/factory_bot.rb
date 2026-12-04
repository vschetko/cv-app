# Lets specs call create(:profile) instead of FactoryBot.create(:profile).
RSpec.configure do |config|
  config.include FactoryBot::Syntax::Methods
end
