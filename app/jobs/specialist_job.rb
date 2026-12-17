# One specialist review. Runs in parallel with the other specialists.
class SpecialistJob < ApplicationJob
  queue_as :default

  # After the last attempt the step is already marked failed; let the run go on.
  retry_on Llm::RetryableError, wait: :polynomially_longer, attempts: 3 do |job, _error|
    ReviewRuns::FanIn.call(job.arguments.first)
  end

  def perform(review_run, role)
    return unless review_run.reviewing?

    review(review_run, role)
    ReviewRuns::FanIn.call(review_run)
  end

  private

  # Non-retryable errors (budget, iteration limit, bad config) fail only this
  # step; Agents::Base has already recorded the error on it.
  def review(review_run, role)
    Agents::Specialist.new(review_run, role:, llm: Llm.client(review_run.llm_provider)).call
  rescue Llm::RetryableError
    raise
  rescue StandardError => e
    Rails.logger.warn("[SpecialistJob] run=#{review_run.id} role=#{role} #{e.class}: #{e.message}")
  end
end
