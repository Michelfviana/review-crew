# Entry point of the agent flow: plan, then fan out one job per specialist.
class ReviewRunJob < ApplicationJob
  queue_as :default

  retry_on Llm::RetryableError, wait: :polynomially_longer, attempts: 3 do |job, error|
    review_run = job.arguments.first
    review_run.agent_steps.planner.queued.each { |step| step.fail!(error.message.truncate(1_000)) }
    review_run.fail!("Planner: #{error.message}")
  end

  def perform(review_run)
    review_run.with_lock { review_run.transition_to!(:planning) if review_run.pending? }
    return unless review_run.planning?

    roles = Agents::Planner.new(review_run, llm: Llm.client(review_run.llm_provider)).call
    return fan_out(review_run, roles) if roles

    # No roles: another worker is planning, or the planner had already failed.
    step = review_run.agent_steps.planner.first
    review_run.fail!("Planner: #{step.error_message}") if step.failed?
  rescue Llm::RetryableError
    raise
  rescue StandardError => e
    review_run.fail!("Planner: #{e.message}")
  end

  private

  def fan_out(review_run, roles)
    moved = review_run.with_lock do
      next false unless review_run.planning?

      roles.each { |role| review_run.agent_steps.find_or_create_by!(role:) }
      review_run.transition_to!(:reviewing)
    end
    ActiveJob.perform_all_later(roles.map { |role| SpecialistJob.new(review_run, role) }) if moved
  end
end
