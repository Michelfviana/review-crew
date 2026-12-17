module Agents
  # AgentStep lifecycle shared by every agent.
  class Base
    def initialize(review_run, llm:)
      @review_run = review_run
      @llm = llm
    end

    private

    attr_reader :review_run, :llm

    # Claims the step for this role and runs the block, which returns the step
    # output. When the claim is lost (another worker has it, or it already
    # ended) the block is skipped and the step is returned as it is.
    # A retried step keeps its token counts: that spend was real.
    def run_step(role)
      step = find_or_create_step(role)
      return step unless step.claim!

      begin
        step.succeed!(output: yield(step))
      rescue Llm::RetryableError => e
        step.requeue!(e.message.truncate(1_000))
        raise
      rescue StandardError => e
        step.fail!(e.message.truncate(1_000))
        raise
      end
      step
    end

    def find_or_create_step(role)
      review_run.agent_steps.find_or_create_by!(role:)
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      review_run.agent_steps.find_by!(role:)
    end

    def converse(step, system:, tools:, terminal:, message:)
      ToolLoop.new(review_run:, step:, llm:, system:, tools:, terminal:).call(message)
    end
  end
end
