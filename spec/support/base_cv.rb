RSpec.configure do |config|
  %i[request system].each do |type|
    config.before(:each, type:) { BaseCv::Import.call }
  end
end
