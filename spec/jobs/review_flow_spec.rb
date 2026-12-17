require "rails_helper"

# End to end through the real jobs and agents, with the deterministic fake model.
RSpec.describe "Review flow", type: :job do
  include ActiveJob::TestHelper

  let(:run) { create(:review_run) }

  def run_flow
    perform_enqueued_jobs { ReviewRunJob.perform_later(run) }
    run.reload
  end

  it "plans, fans out to every specialist, consolidates and completes" do
    run_flow

    expect(run).to be_completed
    expect(run.agent_steps.pluck(:role)).to match_array(AgentStep::ROLES)
    expect(run.agent_steps.map(&:status).uniq).to eq([ "succeeded" ])
    expect(run.findings.kept.pluck(:category)).to include("sql-injection", "code-injection", "mass-assignment")
    expect(run.agent_steps.find_by(role: "reviewer").output["summary"]).to be_present
    expect(run.tokens_used).to be_positive
    expect(run.finished_at).to be >= run.started_at
  end

  it "ignores runs that already ended" do
    run.transition_to!(:failed)
    expect { run_flow }.not_to change { run.reload.agent_steps.count }
  end

  context "when one specialist breaks" do
    before do
      allow(Agents::Specialist).to receive(:new).and_call_original
      allow(Agents::Specialist).to receive(:new).with(anything, hash_including(role: "performance")).and_wrap_original do |original, *args, **kwargs|
        original.call(*args, **kwargs).tap { |agent| allow(agent).to receive(:converse).and_raise(Agents::IterationLimit, "loop") }
      end
    end

    it "still completes with the others and records the failure" do
      run_flow
      expect(run).to be_completed
      expect(run.agent_steps.find_by(role: "performance")).to have_attributes(status: "failed", error_message: "loop")
    end
  end

  context "when every specialist breaks" do
    before do
      allow_any_instance_of(Agents::Specialist).to receive(:converse).and_raise(Agents::BudgetExceeded, "budget")
    end

    it "fails the run without consolidating" do
      run_flow
      expect(run).to be_failed
      expect(run.error_message).to include("Every specialist failed")
      expect(run.agent_steps.find_by(role: "reviewer")).to be_nil
    end
  end

  context "when the model is temporarily unavailable" do
    it "retries, then fails the run with the provider error" do
      allow(Llm).to receive(:client).and_return(instance_double(Llm::Adapters::Fake).tap { |llm|
        allow(llm).to receive(:chat).and_raise(Llm::RateLimited, "slow down")
      })

      run_flow

      expect(run).to be_failed
      expect(run.error_message).to eq("Planner: slow down")
      expect(run.agent_steps.find_by(role: "planner").iterations).to eq(0)
    end
  end

  describe ReviewRuns::FanIn do
    it "consolidates only once even when called repeatedly" do
      run.transition_to!(:planning)
      run.transition_to!(:reviewing)
      create(:agent_step, review_run: run, role: "security", status: "succeeded")

      expect { 2.times { described_class.call(run) } }.to have_enqueued_job(ConsolidateJob).exactly(:once)
      expect(run.reload).to be_consolidating
    end

    it "waits while a specialist is still running" do
      run.transition_to!(:planning)
      run.transition_to!(:reviewing)
      create(:agent_step, review_run: run, role: "security", status: "succeeded")
      create(:agent_step, review_run: run, role: "tests", status: "running")

      expect { described_class.call(run) }.not_to have_enqueued_job(ConsolidateJob)
    end
  end
end
