module ReviewRuns
  # Picks up runs whose job was lost (a failed enqueue after a committed
  # transition, or a worker that died): re-dispatches them, and gives up on
  # runs that are still unfinished long after they were submitted.
  class Recovery
    STALE_AFTER = 10.minutes # well above one LLM call's timeout
    GIVE_UP_AFTER = 1.hour

    def self.call
      ReviewRun.where.not(status: ReviewRun::TERMINAL_STATUSES)
               .where(updated_at: ..STALE_AFTER.ago)
               .find_each { |review_run| new(review_run).call }
    end

    def initialize(review_run)
      @review_run = review_run
    end

    def call
      jobs = []
      fan_in = false

      review_run.with_lock do
        next unless stale?
        next give_up if review_run.created_at <= GIVE_UP_AFTER.ago

        review_run.agent_steps.running.each(&:abandon!)
        review_run.touch # not stale again until another STALE_AFTER passes

        case review_run.status
        when "pending", "planning" then jobs << ReviewRunJob.new(review_run)
        when "consolidating" then jobs << ConsolidateJob.new(review_run)
        when "reviewing"
          unfinished = review_run.agent_steps.specialists.reject(&:finished?)
          fan_in = unfinished.empty?
          jobs.concat(unfinished.map { |step| SpecialistJob.new(review_run, step.role) })
        end
      end

      ActiveJob.perform_all_later(jobs) if jobs.any?
      FanIn.call(review_run) if fan_in
    end

    private

    attr_reader :review_run

    def stale?
      !review_run.terminal? &&
        review_run.updated_at <= STALE_AFTER.ago &&
        !review_run.agent_steps.where(updated_at: STALE_AFTER.ago..).exists?
    end

    def give_up
      message = "The run got stuck and was stopped."
      review_run.agent_steps.where(status: %w[queued running]).each { |step| step.fail!(message) }
      review_run.transition_to!(:failed, error_message: message)
    end
  end
end
