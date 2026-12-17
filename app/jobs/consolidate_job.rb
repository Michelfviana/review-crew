# The reviewer deduplicates and ranks the specialists' findings, then the run completes.
class ConsolidateJob < ApplicationJob
  queue_as :default

  retry_on Llm::RetryableError, wait: :polynomially_longer, attempts: 3 do |job, error|
    review_run = job.arguments.first
    review_run.agent_steps.reviewer.queued.each { |step| step.fail!(error.message.truncate(1_000)) }
    review_run.fail!("Reviewer: #{error.message}")
  end

  def perform(review_run)
    return unless review_run.consolidating?

    step = Agents::Reviewer.new(review_run, llm: Llm.client(review_run.llm_provider)).call
    finish(review_run, step)
  rescue Llm::RetryableError
    raise
  rescue StandardError => e
    review_run.fail!("Reviewer: #{e.message}")
  end

  private

  # A step still running belongs to another worker, which will finish the run.
  def finish(review_run, step)
    review_run.with_lock do
      next unless review_run.consolidating?

      if step.succeeded?
        review_run.transition_to!(:completed)
      elsif step.failed?
        review_run.transition_to!(:failed, error_message: "Reviewer: #{step.error_message}")
      end
    end
  end
end
