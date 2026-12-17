# Entry point of the agent flow. Wave 2 replaces this stub with the
# orchestration: planner -> parallel specialists -> reviewer.
class ReviewRunJob < ApplicationJob
  queue_as :default

  def perform(review_run)
  end
end
