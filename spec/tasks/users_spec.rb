require "rails_helper"
require "rake"

RSpec.describe "Paid access tasks" do
  around do |example|
    Rake.with_application do |rake|
      rake.define_task(Rake::Task, :environment)
      load Rails.root.join("lib/tasks/users.rake")
      example.run
    end
  end

  it "grants and revokes entitlement on an existing normalized account" do
    user = create(:user)
    email = " #{user.email_address.upcase} "
    expect(user).not_to be_paid_llm_access

    Rake::Task["users:grant_paid"].invoke(email)
    expect(user.reload).to be_paid_llm_access

    Rake::Task["users:revoke_paid"].invoke(email)
    expect(user.reload).not_to be_paid_llm_access
  end
end
