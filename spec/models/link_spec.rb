require "rails_helper"

RSpec.describe Link do
  subject(:link) { build(:link) }

  include ActiveSupport::Testing::TimeHelpers

  it "is valid with a label, a URL, display text and a position" do
    expect(link).to be_valid
  end

  %i[label display position].each do |field|
    it "needs #{field}" do
      link.public_send("#{field}=", nil)

      expect(link).not_to be_valid
    end
  end

  %w[https://github.com/ada http://example.com/a?b=c].each do |url|
    it "accepts #{url}" do
      link.url = url

      expect(link).to be_valid
    end
  end

  [ "javascript:alert(1)", "github.com/ada", "https://", "https://exa mple.com", "" ].each do |url|
    it "refuses #{url.inspect}" do
      link.url = url

      expect(link).not_to be_valid
    end
  end

  it "has a LinkedIn icon, a GitHub icon or none" do
    link.icon = "linkedin"
    expect(link).to be_valid

    link.icon = ""
    expect(link).to be_valid
    expect(link.icon).to be_nil

    link.icon = "twitter"
    expect(link).not_to be_valid
  end

  it "moves the Profile's change time when it changes or goes" do
    link.save!

    travel_to 1.day.from_now do
      expect { link.update!(label: "Code") }.to change { link.profile.reload.updated_at }
    end
    travel_to 2.days.from_now do
      expect { link.destroy }.to change { link.profile.reload.updated_at }
    end
  end
end
