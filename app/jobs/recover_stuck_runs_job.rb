# Runs on a schedule (config/recurring.yml).
class RecoverStuckRunsJob < ApplicationJob
  queue_as :default

  def perform = ReviewRuns::Recovery.call
end
