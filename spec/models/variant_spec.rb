require "rails_helper"

RSpec.describe Variant do
  subject(:variant) { build(:variant) }

  it "is valid with a company alone, opening in English" do
    expect(variant).to be_valid
    expect(variant.default_locale).to eq("en")
  end

  it "needs a company" do
    variant.company = " "

    expect(variant).not_to be_valid
    expect(variant.errors).to include(:company)
  end

  it "allows one Variant per company, whatever the case" do
    create(:variant, company: "Acme Corp")
    variant.company = " ACME corp "

    expect(variant).not_to be_valid
    expect(variant.errors.full_messages).to include("Company has already been taken")
    expect { variant.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "opens only in English or Polish" do
    variant.default_locale = "de"

    expect(variant).not_to be_valid
    expect(variant.errors).to include(:default_locale)
    expect { variant.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /CHECK constraint/)
  end

  it "keeps the summary within 1,000 characters and the Why note within 500, in both languages" do
    variant.assign_attributes(summary_en: "a" * 1_000, summary_pl: "a" * 1_000, why_en: "a" * 500, why_pl: "a" * 500)
    expect(variant).to be_valid

    variant.assign_attributes(summary_pl: "a" * 1_001, why_en: "a" * 501)
    expect(variant).not_to be_valid
    expect(variant.errors).to include(:summary_pl, :why_en)
  end

  it "takes an optional email, checked and kept in lower case like the Profile's" do
    variant.email = " Jobs@Example.COM "
    expect(variant).to be_valid
    expect(variant.email).to eq("jobs@example.com")

    variant.email = "  "
    expect(variant).to be_valid
    expect(variant.email).to be_nil

    variant.email = "jobs at example.com"
    expect(variant).not_to be_valid
  end

  it "takes an optional phone number, stripped" do
    variant.phone = " +48 (71) 600-100.200 "
    expect(variant).to be_valid
    expect(variant.phone).to eq("+48 (71) 600-100.200")

    variant.phone = ""
    expect(variant).to be_valid
    expect(variant.phone).to be_nil

    [ "12345", "call me", "+48 600 100 200 300 400", "48+600100200" ].each do |phone|
      variant.phone = phone
      expect(variant).not_to be_valid, phone
    end
  end

  it "takes an optional job title of at most 150 characters, stripped" do
    variant.job_title = " Senior Ruby on Rails Engineer "
    expect(variant).to be_valid
    expect(variant.job_title).to eq("Senior Ruby on Rails Engineer")

    variant.job_title = " "
    expect(variant.job_title).to be_nil

    variant.job_title = "x" * 151
    expect(variant).not_to be_valid
  end

  it "reads the summary and the Why note in the current locale, falling back to English" do
    variant.assign_attributes(summary_en: "English summary", summary_pl: "", why_en: "Because.", why_pl: "Ponieważ.")

    I18n.with_locale(:pl) do
      expect(variant.summary).to eq("English summary")
      expect(variant.why).to eq("Ponieważ.")
    end
  end

  describe "the link" do
    before { variant.save! }

    it "names the company and ends with the token" do
      expect(variant.token).to match(/\A[1-9A-HJ-NP-Za-km-z]{24}\z/)
      expect(variant.link_param).to eq("acme-corp-#{variant.token}")
      expect(variant.to_param).to eq(variant.id.to_s)
    end

    it "finds the Variant by its token alone, so a renamed company keeps the link working" do
      old_link = variant.link_param
      variant.update!(company: "Acme Industries")

      expect(described_class.find_by_link_param(old_link)).to eq(variant)
      expect(described_class.find_by_link_param(variant.link_param)).to eq(variant)
      expect(described_class.find_by_link_param(variant.token)).to eq(variant)
    end

    it "finds nothing for an unknown, blank or malformed link" do
      [ "acme-corp-#{"x" * 24}", "acme-corp-", "", nil, "-", [ variant.link_param ], { "a" => variant.token } ].each do |value|
        expect(described_class.find_by_link_param(value)).to be_nil, value.inspect
      end
    end

    it "gets a new token, after which the old link finds nothing" do
      old_link = variant.link_param
      variant.regenerate_token

      expect(variant.link_param).not_to eq(old_link)
      expect(described_class.find_by_link_param(old_link)).to be_nil
      expect(described_class.find_by_link_param(variant.link_param)).to eq(variant)
    end
  end

  describe "the CV PDF" do
    include ActiveJob::TestHelper

    it "is re-rendered when a Variant is added, its content changes or it gets a new link" do
      expect { variant.save! }.to have_enqueued_job(CvPdfJob)
      expect { variant.update!(why_en: "Because.") }.to have_enqueued_job(CvPdfJob)
      expect { variant.update!(company: "Acme Industries") }.to have_enqueued_job(CvPdfJob)
      expect { variant.choices.create!(item_type: "Skill", item_id: 1, choice: "highlight") }.to have_enqueued_job(CvPdfJob).at_least(:once)
      expect { variant.regenerate_token }.to have_enqueued_job(CvPdfJob)
    end

    it "isn't re-rendered for a save that changes nothing, or a deletion" do
      variant.save!

      expect { variant.update!(why_en: nil) }.not_to have_enqueued_job(CvPdfJob)
      expect { variant.destroy! }.not_to have_enqueued_job(CvPdfJob)
    end

    it "is removed with its digests when the Variant is deleted" do
      other = create(:variant, company: "Babbage & Co")
      variant.save!
      render_cv_pdfs

      variant.destroy!

      expect(CvPdf::DIRECTORY.join("variants/#{variant.id}")).not_to exist
      expect(JSON.parse(CvPdf::DIRECTORY.join("render.json").read)["digests"].keys)
        .to contain_exactly("en", "pl", "variants/#{other.id}/en", "variants/#{other.id}/pl")
      expect(CvPdf.path(:en, other)).to exist
    end
  end

  it "removes its choices and visits with it" do
    variant.save!
    variant.choices.create!(item_type: "Skill", item_id: 1, choice: "hide")
    variant.visits.create!(locale: "en")

    variant.destroy

    expect(VariantChoice.count).to eq(0)
    expect(VariantVisit.count).to eq(0)
  end
end
