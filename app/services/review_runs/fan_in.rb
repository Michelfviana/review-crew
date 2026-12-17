module ReviewRuns
  # Called after each specialist finishes (succeeded or gave up). The last one
  # to finish moves the run to consolidation. The row lock makes the check and
  # the transition atomic, so parallel jobs never consolidate twice.
  class FanIn
    def self.call(review_run) = new(review_run).call

    def initialize(review_run)
      @review_run = review_run
    end

    def call
      enqueue = false

      review_run.with_lock do
        next unless review_run.reviewing?

        steps = review_run.agent_steps.specialists.to_a
        next unless steps.any? && steps.all?(&:finished?)

        if steps.none?(&:succeeded?)
          review_run.transition_to!(:failed, error_message: "Every specialist failed; see the agent steps.")
        else
          review_run.transition_to!(:consolidating)
          enqueue = true
        end
      end

      ConsolidateJob.perform_later(review_run) if enqueue
    end

    private

    attr_reader :review_run
  end
end
