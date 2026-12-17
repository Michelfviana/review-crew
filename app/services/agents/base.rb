module Agents
  # AgentStep lifecycle shared by every agent.
  class Base
    def initialize(review_run, llm:)
      @review_run = review_run
      @llm = llm
    end

    private

    attr_reader :review_run, :llm

    # Creates or reuses the step for this role. The block returns the step output.
    # A retried step keeps its token counts: that spend was real.
    def run_step(role)
      step = review_run.agent_steps.find_or_create_by!(role:)
      begin
        step.assign_attributes(output: {}, error_message: nil, finished_at: nil, latency_ms: nil)
        step.start!
        step.succeed!(output: yield(step))
      rescue StandardError => e
        step.fail!(e.message.truncate(1_000))
        raise
      end
      step
    end

    def converse(step, system:, tools:, terminal:, message:)
      ToolLoop.new(review_run:, step:, llm:, system:, tools:, terminal:).call(message)
    end
  end
end
