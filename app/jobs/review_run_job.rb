# Entry point of the agent flow: plan, then fan out one job per specialist.
class ReviewRunJob < ApplicationJob
  queue_as :default

  retry_on Llm::RetryableError, wait: :polynomially_longer, attempts: 3 do |job, error|
    job.arguments.first.fail!("Planner: #{error.message}")
  end

  def perform(review_run)
    return unless review_run.pending? || review_run.planning?

    review_run.transition_to!(:planning) if review_run.pending?
    roles = Agents::Planner.new(review_run, llm: Llm.client(review_run.llm_provider)).call

    ReviewRun.transaction do
      roles.each { |role| review_run.agent_steps.find_or_create_by!(role:) }
      review_run.transition_to!(:reviewing)
    end
    ActiveJob.perform_all_later(roles.map { |role| SpecialistJob.new(review_run, role) })
  rescue Llm::RetryableError
    raise
  rescue StandardError => e
    review_run.fail!("Planner: #{e.message}")
  end
end
