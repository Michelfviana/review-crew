require "rails_helper"

RSpec.describe "Reviewing a diff", type: :system do
  include ActiveJob::TestHelper

  def submit_sign_in(user)
    visit new_session_path
    fill_in "Email address", with: user.email_address
    fill_in "Password", with: user.password
    click_button "Sign in"
    expect(page).to have_text("Your reviews")
  end

  it "signs up, loads the sample, submits and sees the run page" do
    visit new_registration_path
    fill_in "Email address", with: "dev@example.com"
    fill_in "Password", with: "correct-horse"
    fill_in "Confirm password", with: "correct-horse"
    click_button "Create account"

    expect(page).to have_text("No reviews yet")
    click_link "Start your first review"
    click_link "Load sample diff"
    expect(page).to have_field("Diff", with: /eval\(params\[:formula\]\)/)

    fill_in "Title", with: "Sample review"
    click_button "Start review"

    expect(page).to have_css("h1", text: "Sample review")
    expect(page).to have_text("Waiting for the first agent")
  end

  it "shows the pipeline and report, and keeps disclosures open across a morph refresh" do
    user = create(:user)
    run = create(:review_run, user:, status: "consolidating", started_at: 8.seconds.ago)
    step = create(:agent_step, review_run: run, role: "security", status: "succeeded",
                               input_tokens: 1200, output_tokens: 300, latency_ms: 2400, iterations: 2)
    finding = create(:finding, agent_step: step, severity: "critical", title: "Code injection via eval",
                               suggestion: "Remove eval.")
    create(:finding, agent_step: step, severity: "info", title: "Discarded nit")

    submit_sign_in(user)
    visit review_run_path(run)

    expect(page).to have_css("#pipeline", text: "Security")
    expect(page).to have_css("turbo-cable-stream-source[connected]", visible: :all)
    expect(page).to have_css("#report", text: "Preliminary findings")

    # The broadcast lines in the models drive these updates: no reload, no visit.
    perform_enqueued_jobs do
      finding.update!(kept: true)
      run.update!(status: "completed", finished_at: Time.current)

      expect(page).to have_css("#report h2", text: "Report")
      find("#discarded summary").click
      expect(page).to have_css("details#discarded[open]")

      finding.update!(title: "Remote code execution via eval")

      expect(page).to have_css("#report", text: "Remote code execution via eval")
      expect(page).to have_css("details#discarded[open]")
    end
  end
end
