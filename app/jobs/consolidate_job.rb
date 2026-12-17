# The reviewer deduplicates and ranks the specialists' findings, then the run completes.
class ConsolidateJob < ApplicationJob
  queue_as :default

  retry_on Llm::RetryableError, wait: :polynomially_longer, attempts: 3 do |job, error|
    job.arguments.first.fail!("Reviewer: #{error.message}")
  end

  def perform(review_run)
    return unless review_run.consolidating?

    Agents::Reviewer.new(review_run, llm: Llm.client(review_run.llm_provider)).call
    review_run.transition_to!(:completed)
  rescue Llm::RetryableError
    raise
  rescue StandardError => e
    review_run.fail!("Reviewer: #{e.message}")
  end
end
