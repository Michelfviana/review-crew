require "rails_helper"

RSpec.describe ReviewRun do
  subject(:run) { create(:review_run) }

  it { expect(run).to be_pending }

  it "rejects unknown providers" do
    expect(build(:review_run, llm_provider: "gpt-unknown")).not_to be_valid
  end

  it "rejects oversized diffs" do
    expect(build(:review_run, diff: "x" * (described_class::MAX_DIFF_BYTES + 1))).not_to be_valid
  end

  describe "#transition_to!" do
    it "walks the happy path and stamps times" do
      %w[planning reviewing consolidating completed].each { |s| run.transition_to!(s) }
      expect(run).to be_completed
      expect(run.started_at).to be_present
      expect(run.finished_at).to be >= run.started_at
    end

    it "refuses to skip states" do
      expect { run.transition_to!(:completed) }.to raise_error(described_class::InvalidTransition)
    end

    it "can fail from any non-terminal state, with a reason" do
      run.transition_to!(:planning)
      run.transition_to!(:failed, error_message: "boom")
      expect(run.reload).to have_attributes(status: "failed", error_message: "boom")
    end

    it "cannot leave a terminal state" do
      run.transition_to!(:failed)
      expect { run.transition_to!(:failed) }.to raise_error(described_class::InvalidTransition)
    end
  end

  it "sums token usage against the budget" do
    run.update!(token_budget: 100)
    create(:agent_step, review_run: run, role: "planner", input_tokens: 60, output_tokens: 50)
    expect(run.tokens_used).to eq(110)
    expect(run).to be_budget_exceeded
  end
end
