require "rails_helper"

RSpec.describe "Duplicate job delivery", type: :job do
  include ActiveJob::TestHelper

  let(:llm) { Llm::Adapters::Fake.new }

  before do
    allow(llm).to receive(:chat).and_call_original
    allow(Llm).to receive(:client).and_return(llm)
  end

  it "does not call the model for a specialist another worker is running" do
    run = create(:review_run, status: "reviewing")
    run.agent_steps.create!(role: "security", status: "running")

    SpecialistJob.perform_now(run, "security")

    expect(llm).not_to have_received(:chat)
    expect(run.reload).to be_reviewing
  end

  it "skips a specialist that already succeeded but still fans in" do
    run = create(:review_run, status: "reviewing")
    run.agent_steps.create!(role: "security", status: "succeeded")

    expect { SpecialistJob.perform_now(run, "security") }.to have_enqueued_job(ConsolidateJob)
    expect(llm).not_to have_received(:chat)
  end

  it "consolidates once while the first copy is still working" do
    run = create(:review_run, status: "consolidating")
    run.agent_steps.create!(role: "reviewer", status: "running")

    ConsolidateJob.perform_now(run)

    expect(llm).not_to have_received(:chat)
    expect(run.reload).to be_consolidating
  end

  it "completes without a second model call when the reviewer already succeeded" do
    run = create(:review_run, status: "consolidating")
    run.agent_steps.create!(role: "reviewer", status: "succeeded", output: { "summary" => "kept" })

    ConsolidateJob.perform_now(run)

    expect(llm).not_to have_received(:chat)
    expect(run.reload).to be_completed
    expect(run.agent_steps.sole.output).to eq("summary" => "kept")
  end

  it "reuses the plan of a succeeded planner" do
    run = create(:review_run, status: "planning")
    run.agent_steps.create!(role: "planner", status: "succeeded", output: { "roles" => [ "tests" ] })

    expect { ReviewRunJob.perform_now(run) }.to have_enqueued_job(SpecialistJob).with(run, "tests").exactly(:once)
    expect(llm).not_to have_received(:chat)
  end

  it "does not plan while another worker is planning" do
    run = create(:review_run, status: "planning")
    run.agent_steps.create!(role: "planner", status: "running")

    expect { ReviewRunJob.perform_now(run) }.not_to have_enqueued_job
    expect(llm).not_to have_received(:chat)
    expect(run.reload).to be_planning
  end
end
