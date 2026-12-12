require "rails_helper"

RSpec.describe VariantDraft do
  let!(:rails) { create(:skill, name_en: "Ruby on Rails") }
  let!(:php) { create(:skill, name_en: "PHP") }
  let!(:engines) { create(:experience, company: "Analytical Engines") }
  let!(:shipit) { create(:project, name_en: "shipIT") }

  def draft(json) = described_class.new(text: json.is_a?(String) ? json : json.to_json)

  def errors_of(json)
    record = draft(json)
    expect(record.save).to be(false)
    record.errors.full_messages
  end

  it "adds a Variant with every field and its choices, mapping the names to ids" do
    record = draft(
      company: "Acme Corp", job_title: "Senior Ruby on Rails Engineer", default_locale: "pl",
      summary_en: "Tailored.", summary_pl: "Dopasowane.", why_en: "Trains.", why_pl: "Pociągi.",
      choices: {
        Experience: { "Analytical Engines" => "highlight" },
        Skill: { "Ruby on Rails" => "highlight", "PHP" => "hide" },
        Project: { "shipIT" => "hide" }
      }
    )

    expect(record.save).to be(true)
    expect(record.variant).to be_persisted
    expect(record.variant).to have_attributes(company: "Acme Corp", job_title: "Senior Ruby on Rails Engineer", default_locale: "pl",
      summary_en: "Tailored.", summary_pl: "Dopasowane.", why_en: "Trains.", why_pl: "Pociągi.")
    expect(record.variant.choices.pluck(:item_type, :item_id, :choice)).to contain_exactly(
      [ "Experience", engines.id, "highlight" ], [ "Skill", rails.id, "highlight" ],
      [ "Skill", php.id, "hide" ], [ "Project", shipit.id, "hide" ]
    )
  end

  it "needs only a company, opening in English with every item shown" do
    record = draft(company: "Acme Corp")

    expect(record.save).to be(true)
    expect(record.variant.default_locale).to eq("en")
    expect(record.variant.choices).to be_empty
  end

  it "matches names after collapsing spaces and ignoring case" do
    record = draft(company: "Acme Corp", choices: { Skill: { "  ruby ON rails " => "hide" }, Project: { "SHIPIT" => "highlight" } })

    expect(record.save).to be(true)
    expect(record.variant.choices.pluck(:item_id, :choice)).to contain_exactly([ rails.id, "hide" ], [ shipit.id, "highlight" ])
  end

  it "matches a name with spaces inside it as the page shows it" do
    spaced = create(:experience, company: "Babbage \u00a0 &  Co")

    record = draft(company: "Acme Corp", choices: { Experience: { "Babbage & Co" => "highlight" } })

    expect(record.save).to be(true)
    expect(record.variant.choices.pluck(:item_id)).to eq([ spaced.id ])
  end

  it "applies a choice to every row with that name" do
    other_rails = create(:skill, name_en: "Ruby on Rails")
    second_stint = create(:experience, company: "Analytical Engines")

    record = draft(company: "Acme Corp", choices: { Skill: { "Ruby on Rails" => "highlight" }, Experience: { "Analytical Engines" => "hide" } })

    expect(record.save).to be(true)
    expect(record.variant.choices.pluck(:item_type, :item_id)).to contain_exactly(
      [ "Skill", rails.id ], [ "Skill", other_rails.id ], [ "Experience", engines.id ], [ "Experience", second_stint.id ]
    )
  end

  it "refuses a company that already has a Variant, whatever the case" do
    create(:variant, company: "Acme Corp")

    expect(errors_of(company: "ACME corp")).to eq([ "Company has already been taken" ])
    expect(Variant.count).to eq(1)
  end

  it "reports the Variant's own errors and saves nothing" do
    messages = errors_of(company: "", job_title: "a" * 151, summary_pl: "a" * 1_001, why_en: "a" * 501, default_locale: "de",
      choices: { Skill: { "PHP" => "hide" } })

    expect(messages).to contain_exactly("Company can't be blank", "Job title applied for is too long (maximum is 150 characters)",
      "Summary (PL) is too long (maximum is 1000 characters)", "Why (EN) is too long (maximum is 500 characters)",
      "Default language is not included in the list")
    expect(Variant.count + VariantChoice.count).to eq(0)
  end

  it "refuses text over 20,000 characters" do
    expect(draft('{ "company": "Acme Corp" }'.ljust(20_000)).save).to be(true)
    expect(errors_of(company: "Acme Corp", summary_en: "a" * 19_980)).to eq([ "The draft is longer than 20,000 characters" ])
  end

  it "refuses text that isn't valid JSON, with a fixed message" do
    expect(errors_of("{ company: Acme }")).to eq([ "The draft isn't valid JSON" ])
    expect(errors_of("")).to eq([ "The draft isn't valid JSON" ])
  end

  it "refuses JSON that isn't an object" do
    expect(errors_of("[]")).to eq([ "The draft must be a JSON object" ])
    expect(errors_of('"Acme Corp"')).to eq([ "The draft must be a JSON object" ])
  end

  it "refuses an unknown key" do
    expect(errors_of(company: "Acme Corp", email: "jobs@acme.example")).to eq([ 'Unknown key "email"' ])
  end

  it "refuses a value of the wrong type" do
    expect(errors_of(company: 42, job_title: nil)).to eq([ '"company" must be a string', '"job_title" must be a string' ])
    expect(errors_of(company: "Acme Corp", choices: [])).to eq([ '"choices" must be an object' ])
    expect(errors_of(company: "Acme Corp", choices: { Skill: [ "PHP" ] })).to eq([ '"Skill" must be an object' ])
    expect(errors_of(company: "Acme Corp", choices: { Skill: { "PHP" => true } })).to eq([ 'Skill "PHP" must be a string' ])
  end

  it "refuses an item type other than Experience, Skill or Project" do
    expect(errors_of(company: "Acme Corp", choices: { Education: {}, Variant: {} })).to eq([
      'Unknown item type "Education": use Experience, Skill or Project',
      'Unknown item type "Variant": use Experience, Skill or Project'
    ])
  end

  it "refuses an unknown name" do
    expect(errors_of(company: "Acme Corp", choices: { Skill: { "COBOL" => "hide" }, Project: { "Ruby on Rails" => "hide" } })).to eq([
      'Skill "COBOL" isn\'t on the Base CV', 'Project "Ruby on Rails" isn\'t on the Base CV'
    ])
  end

  it "refuses two spellings of one name in the same type" do
    expect(errors_of(company: "Acme Corp", choices: { Skill: { "PHP" => "hide", "php " => "highlight" }, Project: { "PHP" => "hide" } })).to eq([
      'Skill "php " repeats "PHP"', 'Project "PHP" isn\'t on the Base CV'
    ])
  end

  it "refuses a choice other than highlight or hide" do
    expect(errors_of(company: "Acme Corp", choices: { Skill: { "PHP" => "shown" } })).to eq([
      'Skill "PHP": "shown" isn\'t a choice: use highlight or hide'
    ])
  end

  it "checks the types before the names, and the names before the Variant" do
    expect(errors_of(company: "", extra: 1, choices: { Skill: { "COBOL" => "hide" } })).to eq([ 'Unknown key "extra"' ])
    expect(errors_of(company: "", choices: { Skill: { "COBOL" => "hide" } })).to eq([ 'Skill "COBOL" isn\'t on the Base CV' ])
  end

  it "refuses a key repeated in one object as invalid JSON" do
    expect(errors_of('{ "company": "Acme Corp", "company": "Babbage & Co" }')).to eq([ "The draft isn't valid JSON" ])
    expect(errors_of('{ "company": "Acme Corp", "choices": { "Skill": { "PHP": "hide", "PHP": "highlight" } } }')).to eq([ "The draft isn't valid JSON" ])
  end
end
