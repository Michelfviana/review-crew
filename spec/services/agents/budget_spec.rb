require "rails_helper"
require_relative "scripted_llm"

RSpec.describe "Token budget reservations" do
  include ActiveSupport::Testing::TimeHelpers

  let(:review_run) { create(:review_run) }
  let(:submit) { tool_response("submit_findings", { "findings" => [] }) }

  def review(llm, role) = Agents::Specialist.new(review_run, role:, llm:).call

  # Runs the block while the call is still in flight, as a parallel specialist would.
  def in_flight_llm(response, &while_waiting)
    ScriptedLlm.new(response).tap do |llm|
      llm.define_singleton_method(:chat) do |**request|
        while_waiting.call
        super(**request)
      end
    end
  end

  it "refuses a parallel call that does not fit next to the reservations in flight" do
    review_run.update!(token_budget: 8_000) # one call reserves more than 4_096
    second = ScriptedLlm.new(submit)
    first = in_flight_llm(submit) do
      expect { review(second, "performance") }.to raise_error(Agents::BudgetExceeded)
    end

    review(first, "security")

    expect(second.requests).to be_empty
  end

  it "settles the reservation to the actual usage" do
    review(ScriptedLlm.new(submit), "security")

    expect(review_run.agent_steps.sole).to have_attributes(input_tokens: 10, output_tokens: 5, reserved_tokens: 0)
  end

  it "releases the reservation when the call fails" do
    llm = instance_double(Llm::Adapters::Fake)
    allow(llm).to receive(:chat).and_raise(Llm::Error, "nope")

    expect { review(llm, "security") }.to raise_error(Llm::Error)

    expect(review_run.agent_steps.sole).to have_attributes(input_tokens: 0, reserved_tokens: 0)
  end

  it "counts the input estimate on top of max_tokens" do
    review_run.update!(token_budget: Agents::ToolLoop::MAX_TOKENS + 10)
    llm = ScriptedLlm.new(submit)

    expect { review(llm, "security") }.to raise_error(Agents::BudgetExceeded)
    expect(llm.requests).to be_empty
  end

  context "with real concurrent connections" do
    self.use_transactional_tests = false

    after do
      run = @run
      next unless run

      run.agent_steps.delete_all
      run.delete
      run.user.delete
    end

    it "never grants more than the budget" do
      @run = create(:review_run, token_budget: 4_000)
      steps = AgentStep::SPECIALIST_ROLES.map { |role| @run.agent_steps.create!(role:) }
      gate = Queue.new

      threads = (steps * 2).map do |step|
        Thread.new do
          gate.pop
          ActiveRecord::Base.connection_pool.with_connection { ReviewRun.find(@run.id).reserve_tokens(step, 1_000) }
        end
      end
      threads.size.times { gate << true }

      expect(threads.map(&:value).count(true)).to eq(4)
    end
  end
end
