require "rails_helper"

RSpec.describe User do
  it "normalizes email" do
    expect(create(:user, email_address: " Ada@Example.COM ").email_address).to eq("ada@example.com")
  end

  it "requires a unique email" do
    create(:user, email_address: "ada@example.com")
    expect(build(:user, email_address: "ADA@example.com")).not_to be_valid
  end
end
