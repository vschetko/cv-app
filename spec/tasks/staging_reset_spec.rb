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

  it "removes the CV PDFs of the Variants the empty database no longer has" do
    variant = create(:variant)
    render_cv_pdfs
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("APP_HOST").and_return("staging.shchetkov.dev")
    allow(IO).to receive(:console).and_return(instance_double(IO, getpass: "correct horse battery staple"))
    allow($stdin).to receive(:gets).and_return("owner@example.com\n")
    allow(Rake::Task).to receive(:[]).and_call_original
    allow(Rake::Task).to receive(:[]).with(/\Adb:schema:load:/).and_return(instance_double(Rake::Task, invoke: nil))
    allow(Rake::Task).to receive(:[]).with("db:schema:load:primary")
      .and_return(instance_double(Rake::Task).tap { |load| allow(load).to receive(:invoke) { Variant.delete_all } })

    expect { task.invoke }.to output(/owner@example.com can sign in/).to_stdout

    expect(CvPdf::DIRECTORY.join("variants/#{variant.id}")).not_to exist
    expect(JSON.parse(CvPdf::DIRECTORY.join("render.json").read)["digests"].keys).to contain_exactly("en", "pl")
  ensure
    ENV.delete("DISABLE_DATABASE_ENVIRONMENT_CHECK")
  end
end
