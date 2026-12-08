require "rails_helper"

RSpec.describe User do
  it "needs a password of at least 15 characters" do
    user = build(:user, password: "a" * 14)

    expect(user).not_to be_valid
    expect(user.errors[:password]).to include("is too short (minimum is 15 characters)")

    user.password = "a" * 15
    expect(user).to be_valid
  end

  it "keeps the password when other attributes change" do
    user = create(:user)

    expect(User.find(user.id).update(email_address: "other@example.com")).to be(true)
  end
end
