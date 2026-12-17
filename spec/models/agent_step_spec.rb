require "rails_helper"

RSpec.describe AgentStep do
  subject(:step) { create(:agent_step) }

  it "allows one step per role and run" do
    duplicate = build(:agent_step, review_run: step.review_run, role: step.role)
    expect(duplicate).not_to be_valid
  end

  it "records lifecycle and latency" do
    step.start!
    step.succeed!(output: { "summary" => "ok" })
    expect(step).to have_attributes(status: "succeeded", output: { "summary" => "ok" })
    expect(step.latency_ms).to be >= 0
  end

  it "clears a previous failure when restarted" do
    step.start!
    step.fail!("boom")
    step.start!
    expect(step).to have_attributes(status: "running", error_message: nil, finished_at: nil)
  end

  it "accumulates usage per iteration" do
    2.times { step.record_usage!(Llm::Response.new(input_tokens: 10, output_tokens: 5)) }
    expect(step.reload).to have_attributes(input_tokens: 20, output_tokens: 10, iterations: 2)
  end
end
