require "rails_helper"

# No seeded data: the sample diff goes through the real jobs and agents
# (fake model) and the report is read in the browser.
RSpec.describe "Full review, end to end", type: :system do
  include ActiveJob::TestHelper

  it "turns the sample diff into a ranked report" do
    user = create(:user)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: user.password
    click_button "Sign in"

    visit new_review_run_path
    click_link "Load sample diff"
    fill_in "Title", with: "Risky controller"
    click_button "Start review"
    expect(page).to have_css("h1", text: "Risky controller")

    # Jobs enqueue more jobs (fan-out, then consolidation): drain the queue.
    5.times { perform_enqueued_jobs unless enqueued_jobs.empty? }
    expect(enqueued_jobs).to be_empty

    # No reload: the page reaches "Completed" through Turbo broadcasts.
    expect(page).to have_text("Completed")
    within("#pipeline") do
      AgentStep::ROLES.each { |role| expect(page).to have_text(role.humanize) }
    end
    within("#report") do
      expect(page).to have_text("String interpolation in SQL")
      expect(page).to have_text("Use of eval")
      expect(page).to have_text("Unrestricted params.permit!")
    end
    expect(ReviewRun.sole).to have_attributes(status: "completed", llm_provider: "fake")
  end
end
