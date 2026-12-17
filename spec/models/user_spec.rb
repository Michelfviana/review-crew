require "rails_helper"

RSpec.describe User do
  it "normalizes email" do
    expect(create(:user, email_address: " Ada@Example.COM ").email_address).to eq("ada@example.com")
  end

  it "requires a unique email" do
    create(:user, email_address: "ada@example.com")
    expect(build(:user, email_address: "ADA@example.com")).not_to be_valid
  end

  it "enforces the password minimum on password changes too, not only at sign up" do
    user = create(:user)
    expect(user.update(password: "short", password_confirmation: "short")).to be(false)
    expect(user.errors[:password]).to include("must be at least 8 characters")
  end

  it "leaves the password alone when it is not being changed" do
    user = create(:user)
    expect(User.find(user.id).update(email_address: "new@example.com")).to be(true)
  end
end
