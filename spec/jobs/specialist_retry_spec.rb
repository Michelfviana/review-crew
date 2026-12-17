require "rails_helper"

RSpec.describe SpecialistJob, type: :job do
  include ActiveJob::TestHelper

  let(:review_run) { create(:review_run, status: "reviewing") }
  let(:flaky) { instance_double(Llm::Adapters::Fake) }

  before do
    review_run.agent_steps.create!(role: "security")
    review_run.agent_steps.create!(role: "tests", status: "succeeded")
    allow(flaky).to receive(:chat).and_raise(Llm::RateLimited, "slow down")
    allow(Llm).to receive(:client).and_return(flaky)
  end

  def security_step = review_run.agent_steps.find_by!(role: "security")

  it "keeps the step non-terminal while a retry is waiting" do
    described_class.perform_now(review_run, "security")

    expect(security_step).to have_attributes(status: "queued", error_message: "slow down")
    ReviewRuns::FanIn.call(review_run)
    expect(review_run.reload).to be_reviewing
  end

  it "fails the step and advances only after the last attempt" do
    perform_enqueued_jobs(only: described_class) { described_class.perform_later(review_run, "security") }

    expect(flaky).to have_received(:chat).exactly(3).times
    expect(security_step).to have_attributes(status: "failed", error_message: "slow down")
    expect(review_run.reload).to be_consolidating
  end
end
