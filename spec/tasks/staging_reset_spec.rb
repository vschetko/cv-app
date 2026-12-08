require "rails_helper"
require "rake"

RSpec.describe "staging:reset" do
  before(:context) { Rails.application.load_tasks if Rake::Task.tasks.none? { _1.name == "staging:reset" } }

  subject(:task) { Rake::Task["staging:reset"] }

  after { task.reenable }

  [ nil, "shchetkov.dev", "localhost" ].each do |host|
    it "refuses to run when APP_HOST is #{host.inspect}" do
      create(:user)
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("APP_HOST").and_return(host)

      expect { task.invoke }
        .to raise_error(SystemExit)
        .and output(/runs only on Staging \(APP_HOST=staging\.shchetkov\.dev\)/).to_stderr
      expect(ENV.fetch("DISABLE_DATABASE_ENVIRONMENT_CHECK", nil)).to be_nil
      expect(User.count).to eq(1)
    end
  end
end
