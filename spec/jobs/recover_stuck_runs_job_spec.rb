require "rails_helper"

RSpec.describe RecoverStuckRunsJob, type: :job do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  def stuck_run(status, steps: {})
    travel_to(20.minutes.ago) do
      create(:review_run, status:).tap do |run|
        steps.each { |role, step_status| run.agent_steps.create!(role:, status: step_status) }
      end
    end
  end

  def recover = described_class.perform_now

  # Model changes also enqueue Turbo broadcasts, which are not part of the flow.
  def flow_jobs = enqueued_jobs.pluck("job_class").grep_v(/Broadcast/)

  it "re-dispatches a pending run whose job was lost" do
    run = stuck_run("pending")

    expect { recover }.to have_enqueued_job(ReviewRunJob).with(run)
  end

  it "re-dispatches only the unfinished specialists and releases dead claims" do
    run = stuck_run("reviewing", steps: { "security" => "running", "tests" => "succeeded" })
    run.agent_steps.find_by!(role: "security").update_columns(reserved_tokens: 500)

    expect { recover }.to have_enqueued_job(SpecialistJob).with(run, "security").exactly(:once)
    expect(flow_jobs).to eq([ "SpecialistJob" ])
    expect(run.agent_steps.find_by!(role: "security"))
      .to have_attributes(status: "queued", reserved_tokens: 0, input_tokens: 500)
  end

  it "fans in a reviewing run whose specialists all finished" do
    run = stuck_run("reviewing", steps: { "tests" => "succeeded" })

    expect { recover }.to have_enqueued_job(ConsolidateJob).with(run)
    expect(run.reload).to be_consolidating
  end

  it "re-dispatches a consolidating run" do
    run = stuck_run("consolidating", steps: { "reviewer" => "running" })

    expect { recover }.to have_enqueued_job(ConsolidateJob).with(run)
    expect(run.agent_steps.sole).to be_queued
  end

  it "does not re-dispatch again on the next tick" do
    stuck_run("pending")

    expect { 2.times { recover } }.to have_enqueued_job(ReviewRunJob).exactly(:once)
  end

  it "leaves fresh and recently active runs alone" do
    create(:review_run)
    active = stuck_run("reviewing", steps: { "security" => "running" })
    active.agent_steps.sole.touch

    expect { recover }.not_to change { flow_jobs }
  end

  it "fails a run that is still stuck after an hour" do
    run = travel_to(2.hours.ago) { create(:review_run, status: "reviewing") }
    run.agent_steps.create!(role: "security", status: "running").update_columns(updated_at: 2.hours.ago)

    expect { recover }.not_to change { flow_jobs }
    expect(run.reload).to have_attributes(status: "failed", error_message: a_string_including("stuck"))
    expect(run.agent_steps.sole).to be_failed
  end

  it "ignores finished runs" do
    stuck_run("completed")

    expect { recover }.not_to change { flow_jobs }
  end

  it "is scheduled" do
    config = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))

    expect(config["production"].values.pluck("class")).to include(described_class.name)
  end
end
